import { getRequestEvent } from '$app/server';
import { error } from '@sveltejs/kit';
import type { SessionUser } from './auth';
import type { userRole } from './db/schema';

export type Role = (typeof userRole.enumValues)[number];

export type Permission =
	| 'create_urls'
	| 'use_custom_slugs'
	| 'view_all_urls'
	| 'delete_any_url'
	| 'manage_users'
	| 'ban_users';

const rolePermissions: Record<Role, readonly Permission[]> = {
	user: ['create_urls'],
	trusted: ['create_urls', 'use_custom_slugs'],
	admin: [
		'create_urls',
		'use_custom_slugs',
		'view_all_urls',
		'delete_any_url',
		'manage_users',
		'ban_users'
	]
};

export function can(user: SessionUser | null, permission: Permission): boolean {
	if (!user || user.isBanned) return false;
	return rolePermissions[user.role].includes(permission);
}

export function requirePermission(permission: Permission): SessionUser {
	const { user } = getRequestEvent().locals;

	if (!user) error(401, 'Unauthorized');
	if (!can(user, permission)) error(403, 'Forbidden');

	return user;
}
