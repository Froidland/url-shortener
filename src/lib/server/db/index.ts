import { drizzle } from 'drizzle-orm/postgres-js';
import * as schema from './schema';
import { relations } from './relations';
import { dev } from '$app/env';
import { PRIVATE_DATABASE_URL } from '$app/env/private';

export const db = drizzle({
	connection: PRIVATE_DATABASE_URL,
	schema,
	relations,
	casing: 'snake_case',
	logger: dev
});
