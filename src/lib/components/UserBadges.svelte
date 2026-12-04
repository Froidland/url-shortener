<script lang="ts">
	type Props = {
		role?: 'user' | 'trusted' | 'admin';
		isBanned: boolean;
	};

	let { role = 'user', isBanned }: Props = $props();

	const roleClasses = {
		user: 'border-zinc-800 text-zinc-500',
		trusted: 'border-sky-900 text-sky-400',
		admin: 'border-amber-900 text-amber-400'
	};
</script>

<span class="inline-flex gap-1">
	{#if role !== 'user'}
		<span class="border px-1.5 py-0.5 text-[10px] tracking-widest uppercase {roleClasses[role]}">
			{role}
		</span>
	{/if}
	{#if isBanned}
		<span
			class="border border-red-900 px-1.5 py-0.5 text-[10px] tracking-widest text-red-400 uppercase"
		>
			banned
		</span>
	{/if}
</span>
