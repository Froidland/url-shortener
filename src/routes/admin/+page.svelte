<script lang="ts">
	import { page } from '$app/state';
	import { resolve } from '$app/paths';
	import { toast } from 'svelte-sonner';
	import { Ban, Copy, Trash2 } from '#lib/components/icons/index.ts';
	import * as Table from '#lib/components/ui/table/index.ts';
	import Tooltip from '#lib/components/Tooltip.svelte';
	import UserBadges from '#lib/components/UserBadges.svelte';
	import { adminDeleteUrl, banUser, getAllUrls, unbanUser } from '#lib/remote/admin.remote.ts';
	import { fromNow, withSearchParams } from '#lib/utils.ts';

	const statuses = ['active', 'deleted', 'all'] as const;
	const limit = 25;

	let search = $derived(page.url.searchParams.get('q') ?? '');
	let status = $derived(
		statuses.find((s) => s === page.url.searchParams.get('status')) ?? 'active'
	);
	let userId = $derived(page.url.searchParams.get('user') ?? undefined);
	let offset = $derived(Math.max(0, Number(page.url.searchParams.get('offset')) || 0));

	let data = $derived(await getAllUrls({ search, status, userId, limit, offset }));

	let host = $derived(page.url.origin);

	function withParams(changes: Record<string, string | null>) {
		return withSearchParams(page.url.searchParams, changes);
	}

	async function copyText(text: string, label: string) {
		try {
			await navigator.clipboard.writeText(text);
		} catch {
			toast.error(`An error occurred while copying the ${label}.`);
			return;
		}
		toast.success(`${label[0].toUpperCase()}${label.slice(1)} copied!`);
	}

	function deleteEntry(slug: string) {
		if (!confirm(`Delete ${host}/${slug}?`)) return;

		toast.promise(adminDeleteUrl({ slug }).updates(getAllUrls), {
			loading: 'Deleting URL...',
			success: 'URL deleted!',
			error: 'An error occurred while deleting the URL.'
		});
	}

	function ban(user: { id: string; discordUsername: string }) {
		if (
			!confirm(
				`Ban ${user.discordUsername}? This signs them out and deletes all of their active URLs.`
			)
		) {
			return;
		}

		toast.promise(banUser({ userId: user.id }).updates(getAllUrls), {
			loading: 'Banning user...',
			success: ({ removedUrls }) =>
				`${user.discordUsername} banned, ${removedUrls} URL${removedUrls === 1 ? '' : 's'} removed.`,
			error: 'An error occurred while banning the user.'
		});
	}

	function unban(user: { id: string; discordUsername: string }) {
		if (!confirm(`Unban ${user.discordUsername}? Their deleted URLs stay deleted.`)) return;

		toast.promise(unbanUser({ userId: user.id }).updates(getAllUrls), {
			loading: 'Unbanning user...',
			success: `${user.discordUsername} unbanned.`,
			error: 'An error occurred while unbanning the user.'
		});
	}
</script>

<svelte:head>
	<title>Admin · URLs</title>
</svelte:head>

<form method="get" class="mb-4 flex flex-wrap items-center gap-2" data-sveltekit-keepfocus>
	<input
		class="min-w-60 flex-1 border border-zinc-800 bg-zinc-950 px-3 py-1.5 text-xs text-zinc-100 transition-colors outline-none placeholder:text-zinc-700 focus:border-zinc-600"
		type="search"
		name="q"
		placeholder="Search slug, destination or username"
		value={search}
	/>
	<select
		class="border border-zinc-800 bg-zinc-950 px-2 py-1.5 text-xs text-zinc-300 outline-none focus:border-zinc-600"
		name="status"
		value={status}
		onchange={(e) => e.currentTarget.form?.requestSubmit()}
	>
		<option value="active">Active</option>
		<option value="deleted">Deleted</option>
		<option value="all">All</option>
	</select>
	{#if userId}
		<input type="hidden" name="user" value={userId} />
	{/if}
	<button class="btn cursor-pointer btn-secondary text-xs">Search</button>
</form>

{#if userId}
	<div class="mb-4 flex items-center gap-2 text-xs text-zinc-400">
		<span class="border border-zinc-800 px-2 py-1">
			Created by
			<span class="text-zinc-100">{data.filteredUser?.discordUsername ?? userId}</span>
		</span>
		<a
			href={resolve(`/admin?${withParams({ user: null, offset: null })}`)}
			class="text-zinc-500 transition-colors hover:text-zinc-200"
		>
			Clear
		</a>
	</div>
{/if}

<Table.Root class="w-full border border-zinc-800">
	<Table.Header>
		<Table.Row class="border-b border-zinc-800 bg-zinc-900">
			<Table.Head
				class="w-40 border-r border-zinc-800 px-4 py-2.5 text-xs font-medium tracking-widest text-zinc-500 uppercase"
			>
				Slug
			</Table.Head>
			<Table.Head
				class="border-r border-zinc-800 px-4 py-2.5 text-xs font-medium tracking-widest text-zinc-500 uppercase"
			>
				Destination
			</Table.Head>
			<Table.Head
				class="w-48 border-r border-zinc-800 px-4 py-2.5 text-xs font-medium tracking-widest text-zinc-500 uppercase"
			>
				Creator
			</Table.Head>
			<Table.Head
				class="w-32 border-r border-zinc-800 px-4 py-2.5 text-xs font-medium tracking-widest text-zinc-500 uppercase"
			>
				When
			</Table.Head>
			<Table.Head
				class="w-20 border-r border-zinc-800 px-4 py-2.5 text-center text-xs font-medium tracking-widest text-zinc-500 uppercase"
			>
				Clicks
			</Table.Head>
			<Table.Head
				class="w-24 border-r border-zinc-800 px-4 py-2.5 text-xs font-medium tracking-widest text-zinc-500 uppercase"
			>
				Status
			</Table.Head>
			<Table.Head
				class="w-24 px-4 py-2.5 text-center text-xs font-medium tracking-widest text-zinc-500 uppercase"
			>
				Actions
			</Table.Head>
		</Table.Row>
	</Table.Header>
	<Table.Body>
		{#each data.urls as url (url.slug)}
			<Table.Row
				class="border-b border-zinc-800 bg-zinc-950 transition-colors last:border-b-0 hover:bg-zinc-900"
			>
				<Table.Cell class="border-r border-zinc-800 px-4 py-2.5 text-xs font-medium text-zinc-200">
					<span class="break-all">{url.slug}</span>
				</Table.Cell>
				<Table.Cell class="border-r border-zinc-800 px-4 py-2.5">
					<div class="flex items-start gap-2">
						<span
							class="line-clamp-2 flex-1 text-xs break-all text-zinc-400"
							title={url.destination}
						>
							{url.destination}
						</span>
						<button
							type="button"
							title="Copy destination"
							onclick={() => copyText(url.destination, 'destination')}
							class="shrink-0 cursor-pointer text-zinc-600 transition-colors hover:text-zinc-300"
						>
							<Copy size="14" />
						</button>
					</div>
				</Table.Cell>
				<Table.Cell class="border-r border-zinc-800 px-4 py-2.5 text-xs">
					{#if url.creator}
						<div class="flex flex-col gap-1">
							<a
								href={resolve(`/admin?${withParams({ user: url.creator.id, offset: null })}`)}
								class="text-zinc-300 transition-colors hover:text-zinc-100"
							>
								{url.creator.discordUsername}
							</a>
							<UserBadges role={url.creator.role} isBanned={url.creator.isBanned} />
						</div>
					{:else}
						<span class="text-zinc-600">anonymous</span>
					{/if}
				</Table.Cell>
				<Table.Cell class="border-r border-zinc-800 px-4 py-2.5 text-xs text-zinc-500">
					<Tooltip text={url.createdAt.toLocaleString()}>
						{fromNow(url.createdAt)}
					</Tooltip>
				</Table.Cell>
				<Table.Cell class="border-r border-zinc-800 px-4 py-2.5 text-center text-xs text-zinc-400">
					{url.clicks}
				</Table.Cell>
				<Table.Cell class="border-r border-zinc-800 px-4 py-2.5 text-xs">
					{#if url.deletedAt}
						<Tooltip text={`Deleted ${url.deletedAt.toLocaleString()}`}>
							<span class="text-zinc-600">Deleted</span>
						</Tooltip>
					{:else}
						<span class="text-green-400">Active</span>
					{/if}
				</Table.Cell>
				<Table.Cell class="px-4 py-2.5">
					<div class="flex items-center justify-center gap-1">
						{#if !url.deletedAt}
							<button
								type="button"
								title="Delete URL"
								onclick={() => deleteEntry(url.slug)}
								class="group btn inline-flex h-7 w-7 cursor-pointer items-center justify-center btn-destructive p-0"
							>
								<Trash2 size="14" class="text-red-600 transition-colors group-hover:text-red-400" />
							</button>
						{/if}
						{#if url.creator && url.creator.role !== 'admin'}
							{#if url.creator.isBanned}
								<button
									type="button"
									title="Unban creator"
									onclick={() => url.creator && unban(url.creator)}
									class="btn h-7 cursor-pointer btn-secondary px-2 text-xs"
								>
									Unban
								</button>
							{:else}
								<button
									type="button"
									title="Ban creator"
									onclick={() => url.creator && ban(url.creator)}
									class="group btn inline-flex h-7 w-7 cursor-pointer items-center justify-center btn-destructive p-0"
								>
									<Ban size="14" class="text-red-600 transition-colors group-hover:text-red-400" />
								</button>
							{/if}
						{/if}
					</div>
				</Table.Cell>
			</Table.Row>
		{:else}
			<Table.Row class="bg-zinc-950">
				<Table.Cell colspan={7} class="px-4 py-8 text-center text-xs text-zinc-600">
					No URLs match these filters.
				</Table.Cell>
			</Table.Row>
		{/each}
	</Table.Body>
</Table.Root>

<div class="mt-4 flex items-center justify-between text-xs text-zinc-500">
	<span>
		{#if data.total > 0}
			{offset + 1}–{Math.min(offset + limit, data.total)} of {data.total}
		{/if}
	</span>
	<div class="flex gap-1">
		{#if offset > 0}
			<a
				href={resolve(`/admin?${withParams({ offset: String(Math.max(0, offset - limit)) })}`)}
				class="btn btn-secondary text-xs"
			>
				Previous
			</a>
		{/if}
		{#if offset + limit < data.total}
			<a
				href={resolve(`/admin?${withParams({ offset: String(offset + limit) })}`)}
				class="btn btn-secondary text-xs"
			>
				Next
			</a>
		{/if}
	</div>
</div>
