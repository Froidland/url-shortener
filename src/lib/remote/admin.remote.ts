import { command, query, requested } from '$app/server';
import { error } from '@sveltejs/kit';
import { and, count, desc, eq, ilike, isNotNull, isNull, ne, or, sql } from 'drizzle-orm';
import { z } from 'zod/v4';
import { cache } from '#lib/server/cache.ts';
import { db } from '#lib/server/db/index.ts';
import { clicks, sessions, urls, userRole, users } from '#lib/server/db/schema.ts';
import { requirePermission } from '#lib/server/permissions.ts';

const pagination = {
	limit: z.number().int().min(1).max(100).default(25),
	offset: z.number().int().min(0).default(0)
};

function contains(search: string) {
	return `%${search.replace(/[\\%_]/g, '\\$&')}%`;
}

const REFRESH_LIMIT = 10;

async function refreshAdminQueries() {
	await Promise.all([
		requested(getAllUrls, REFRESH_LIMIT).refreshAll(),
		requested(getUsers, REFRESH_LIMIT).refreshAll()
	]);
}

export const getAllUrls = query(
	z.object({
		search: z.string().trim().max(200).default(''),
		status: z.enum(['active', 'deleted', 'all']).default('active'),
		userId: z.string().max(24).optional(),
		...pagination
	}),
	async ({ search, status, userId, limit, offset }) => {
		requirePermission('view_all_urls');

		const where = and(
			status === 'active' ? isNull(urls.deletedAt) : undefined,
			status === 'deleted' ? isNotNull(urls.deletedAt) : undefined,
			userId ? eq(urls.userId, userId) : undefined,
			search
				? or(
						ilike(urls.slug, contains(search)),
						ilike(urls.destination, contains(search)),
						ilike(users.discordUsername, contains(search))
					)
				: undefined
		);

		const [rows, [{ total }], filteredUser] = await Promise.all([
			db
				.select({
					slug: urls.slug,
					destination: urls.destination,
					createdAt: urls.createdAt,
					deletedAt: urls.deletedAt,
					clicks:
						sql<number>`(select count(*)::int from ${clicks} where ${clicks.urlSlug} = ${urls.slug})`.as(
							'clicks'
						),
					creator: {
						id: users.id,
						discordUsername: users.discordUsername,
						role: users.role,
						isBanned: users.isBanned
					}
				})
				.from(urls)
				.leftJoin(users, eq(urls.userId, users.id))
				.where(where)
				.orderBy(desc(urls.createdAt), urls.slug)
				.limit(limit)
				.offset(offset),
			db
				.select({ total: count() })
				.from(urls)
				.leftJoin(users, eq(urls.userId, users.id))
				.where(where),
			userId
				? db.query.users.findFirst({
						where: { id: userId },
						columns: { id: true, discordUsername: true }
					})
				: undefined
		]);

		return { urls: rows, total, filteredUser: filteredUser ?? null, limit, offset };
	}
);

export const adminDeleteUrl = command(z.object({ slug: z.string() }), async ({ slug }) => {
	requirePermission('delete_any_url');

	const [deleted] = await db
		.update(urls)
		.set({ deletedAt: new Date() })
		.where(and(eq(urls.slug, slug), isNull(urls.deletedAt)))
		.returning({ slug: urls.slug });

	if (!deleted) error(404, 'URL not found');

	await cache.delete({ key: `slug:${slug}` });
	await refreshAdminQueries();
});

const userIdSchema = z.object({ userId: z.string() });

export const banUser = command(userIdSchema, async ({ userId }) => {
	const admin = requirePermission('ban_users');

	if (userId === admin.id) error(400, 'You cannot ban yourself');

	const removed = await db.transaction(async (tx) => {
		const [banned] = await tx
			.update(users)
			.set({ isBanned: true, updatedAt: new Date() })
			.where(and(eq(users.id, userId), ne(users.role, 'admin')))
			.returning({ id: users.id });

		if (!banned) error(400, 'User not found, or is an admin');

		await tx.delete(sessions).where(eq(sessions.userId, userId));

		return tx
			.update(urls)
			.set({ deletedAt: new Date() })
			.where(and(eq(urls.userId, userId), isNull(urls.deletedAt)))
			.returning({ slug: urls.slug });
	});

	if (removed.length > 0) {
		await cache.deleteMany({ keys: removed.map(({ slug }) => `slug:${slug}`) });
	}
	await refreshAdminQueries();

	return { removedUrls: removed.length };
});

export const unbanUser = command(userIdSchema, async ({ userId }) => {
	requirePermission('ban_users');

	const [unbanned] = await db
		.update(users)
		.set({ isBanned: false, updatedAt: new Date() })
		.where(eq(users.id, userId))
		.returning({ id: users.id });

	if (!unbanned) error(404, 'User not found');

	await refreshAdminQueries();
});

export const getUsers = query(
	z.object({
		search: z.string().trim().max(200).default(''),
		role: z.enum([...userRole.enumValues, 'all']).default('all'),
		banned: z.enum(['all', 'banned', 'not_banned']).default('all'),
		...pagination
	}),
	async ({ search, role, banned, limit, offset }) => {
		requirePermission('manage_users');

		const where = and(
			search
				? or(
						ilike(users.discordUsername, contains(search)),
						ilike(users.discordId, contains(search))
					)
				: undefined,
			role !== 'all' ? eq(users.role, role) : undefined,
			banned !== 'all' ? eq(users.isBanned, banned === 'banned') : undefined
		);

		const [rows, [{ total }]] = await Promise.all([
			db
				.select({
					id: users.id,
					discordId: users.discordId,
					discordUsername: users.discordUsername,
					role: users.role,
					isBanned: users.isBanned,
					createdAt: users.createdAt,
					activeUrls:
						sql<number>`(select count(*)::int from ${urls} where ${urls.userId} = ${users.id} and ${urls.deletedAt} is null)`.as(
							'active_urls'
						),
					totalUrls:
						sql<number>`(select count(*)::int from ${urls} where ${urls.userId} = ${users.id})`.as(
							'total_urls'
						)
				})
				.from(users)
				.where(where)
				.orderBy(desc(users.createdAt), users.id)
				.limit(limit)
				.offset(offset),
			db.select({ total: count() }).from(users).where(where)
		]);

		return { users: rows, total, limit, offset };
	}
);

export const setUserRole = command(
	z.object({ userId: z.string(), role: z.enum(userRole.enumValues) }),
	async ({ userId, role }) => {
		const admin = requirePermission('manage_users');

		if (userId === admin.id) error(400, 'You cannot change your own role');

		const [updated] = await db
			.update(users)
			.set({ role, updatedAt: new Date() })
			.where(eq(users.id, userId))
			.returning({ id: users.id });

		if (!updated) error(404, 'User not found');

		await refreshAdminQueries();
	}
);
