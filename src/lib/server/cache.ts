import { BentoCache, bentostore } from 'bentocache';
import { memoryDriver } from 'bentocache/drivers/memory';
import { redisBusDriver, redisDriver } from 'bentocache/drivers/redis';
import { PRIVATE_REDIS_URL } from '$app/env/private';
import Redis from 'ioredis';

const cacheRedis = new Redis(PRIVATE_REDIS_URL, { lazyConnect: true });

export const cache = new BentoCache({
	default: 'multitier',
	ttl: '1h',
	grace: '6h',
	stores: {
		multitier: bentostore()
			.useL1Layer(memoryDriver({ maxSize: '20mb' }))
			.useL2Layer(redisDriver({ connection: cacheRedis }))
			.useBus(redisBusDriver({ connection: cacheRedis }))
	}
});
