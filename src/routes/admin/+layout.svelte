<script lang="ts">
	import { page } from '$app/state';
	import { resolve } from '$app/paths';
	import type { Snippet } from 'svelte';

	type Props = {
		children: Snippet;
	};

	let { children }: Props = $props();

	const tabs = [
		{ route: '/admin', label: 'URLs' },
		{ route: '/admin/users', label: 'Users' }
	] as const;
</script>

<div>
	<div class="mb-5 flex items-baseline justify-between">
		<h1 class="text-base font-medium tracking-tight text-zinc-100">Admin</h1>
		<nav class="flex gap-1">
			{#each tabs as tab (tab.route)}
				<a
					href={resolve(tab.route)}
					class="border px-3 py-1.5 text-xs font-medium transition-colors {page.route.id ===
					tab.route
						? 'border-zinc-100 bg-zinc-100 text-zinc-950'
						: 'border-zinc-800 text-zinc-400 hover:border-zinc-600 hover:text-zinc-200'}"
				>
					{tab.label}
				</a>
			{/each}
		</nav>
	</div>

	{@render children()}
</div>
