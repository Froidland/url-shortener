import { defineEnvVars } from '@sveltejs/kit/env';
import { building } from '$app/env';

// Docker images are built without `.env`, so values are only enforced when the app runs.
function required(value: string | undefined): string {
	if (!value && !building) throw new Error('Value is missing.');
	return value ?? '';
}

export const variables = defineEnvVars({
	PRIVATE_DISCORD_CLIENT_ID: { schema: required },
	PRIVATE_DISCORD_CLIENT_SECRET: { schema: required },
	PRIVATE_DISCORD_REDIRECT_URI: { schema: required },
	PRIVATE_REDIS_URL: { schema: required },
	PRIVATE_DATABASE_URL: { schema: required }
});
