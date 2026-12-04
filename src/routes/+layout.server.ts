import { can } from '#lib/server/permissions.ts';
import type { LayoutServerLoad } from './$types';

export const load: LayoutServerLoad = async ({ locals }) => {
	const user = locals.user;

	return {
		user: {
			isLoggedIn: user !== null,
			isBanned: user?.isBanned ?? false,
			canCreateUrls: can(user, 'create_urls'),
			canUseCustomSlugs: can(user, 'use_custom_slugs'),
			isAdmin: can(user, 'manage_users')
		}
	};
};
