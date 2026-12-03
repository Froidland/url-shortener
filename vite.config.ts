import adapter from '@sveltejs/adapter-node';
import { vitePreprocess } from '@sveltejs/vite-plugin-svelte';
import { sveltekit } from '@sveltejs/kit/vite';
import { defineConfig } from 'vite';
import tailwindcss from '@tailwindcss/vite';

export default defineConfig(() => {
	return {
		plugins: [
			tailwindcss(),
			sveltekit({
				// Consult https://kit.svelte.dev/docs/integrations#preprocessors
				// for more information about preprocessors
				preprocess: vitePreprocess(),
				compilerOptions: { experimental: { async: true } },
				// adapter-auto only supports some environments, see https://kit.svelte.dev/docs/adapter-auto for a list.
				// If your environment is not supported or you settled on a specific environment, switch out the adapter.
				// See https://kit.svelte.dev/docs/adapters for more information about adapters.
				adapter: adapter(),
				experimental: { remoteFunctions: true }
			})
		],
		optimizeDeps: { include: ['@internationalized/date'] },
		resolve: { dedupe: ['@internationalized/date'] }
	};
});
