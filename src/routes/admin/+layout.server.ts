import { error } from '@sveltejs/kit';
import { can } from '#lib/server/permissions.ts';
import type { LayoutServerLoad } from './$types';

export const load: LayoutServerLoad = async ({ locals }) => {
	const user = locals.user;

	if (!user || !can(user, 'view_all_urls')) error(404, 'Not found');

	return { adminId: user.id };
};
