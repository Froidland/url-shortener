<script lang="ts">
	import { page } from '$app/state';
	import { resolve } from '$app/paths';
	import { Select } from 'bits-ui';
	import { toast } from 'svelte-sonner';
	import { Ban } from '#lib/components/icons/index.ts';
	import * as Table from '#lib/components/ui/table/index.ts';
	import Tooltip from '#lib/components/Tooltip.svelte';
	import UserBadges from '#lib/components/UserBadges.svelte';
	import { banUser, getUsers, setUserRole, unbanUser } from '#lib/remote/admin.remote.ts';
	import { fromNow, withSearchParams } from '#lib/utils.ts';
	import type { PageData } from './$types';

	type Props = {
		data: PageData;
	};

	let { data }: Props = $props();

	const roles = ['user', 'trusted', 'admin'] as const;
	type Role = (typeof roles)[number];
	const roleFilters = ['all', ...roles] as const;
	const bannedFilters = ['all', 'banned', 'not_banned'] as const;
	const limit = 25;
	const roleLabels: Record<Role, string> = { user: 'User', trusted: 'Trusted', admin: 'Admin' };

	let search = $derived(page.url.searchParams.get('q') ?? '');
	let role = $derived(roleFilters.find((r) => r === page.url.searchParams.get('role')) ?? 'all');
	let banned = $derived(
		bannedFilters.find((b) => b === page.url.searchParams.get('banned')) ?? 'all'
	);
	let offset = $derived(Math.max(0, Number(page.url.searchParams.get('offset')) || 0));

	let result = $derived(await getUsers({ search, role, banned, limit, offset }));

	type User = (typeof result.users)[number];

	function withParams(changes: Record<string, string | null>) {
		return withSearchParams(page.url.searchParams, changes);
	}

	function changeRole(user: User, newRole: string) {
		const next = roles.find((r) => r === newRole);
		if (!next || next === user.role) return;
		if (
			(next === 'admin' || user.role === 'admin') &&
			!confirm(`Change ${user.discordUsername}'s role from ${user.role} to ${next}?`)
		) {
			return;
		}

		toast.promise(setUserRole({ userId: user.id, role: next }).updates(getUsers), {
			loading: 'Updating role...',
			success: `${user.discordUsername} is now ${next}.`,
			error: 'An error occurred while updating the role.'
		});
	}

	function ban(user: User) {
		const urls = `${user.activeUrls} active URL${user.activeUrls === 1 ? '' : 's'}`;
		if (!confirm(`Ban ${user.discordUsername}? This signs them out and deletes their ${urls}.`)) {
			return;
		}

		toast.promise(banUser({ userId: user.id }).updates(getUsers), {
			loading: 'Banning user...',
			success: ({ removedUrls }) =>
				`${user.discordUsername} banned, ${removedUrls} URL${removedUrls === 1 ? '' : 's'} removed.`,
			error: 'An error occurred while banning the user.'
		});
	}

	function unban(user: User) {
		if (!confirm(`Unban ${user.discordUsername}? Their deleted URLs stay deleted.`)) return;

		toast.promise(unbanUser({ userId: user.id }).updates(getUsers), {
			loading: 'Unbanning user...',
			success: `${user.discordUsername} unbanned.`,
			error: 'An error occurred while unbanning the user.'
		});
	}
</script>

<svelte:head>
	<title>Admin · Users</title>
</svelte:head>

<form method="get" class="mb-4 flex flex-wrap items-center gap-2" data-sveltekit-keepfocus>
	<input
		class="min-w-60 flex-1 border border-zinc-800 bg-zinc-950 px-3 py-1.5 text-xs text-zinc-100 transition-colors outline-none placeholder:text-zinc-700 focus:border-zinc-600"
		type="search"
		name="q"
		placeholder="Search username or Discord ID"
		value={search}
	/>
	<select
		class="border border-zinc-800 bg-zinc-950 px-2 py-1.5 text-xs text-zinc-300 outline-none focus:border-zinc-600"
		name="role"
		value={role}
		onchange={(e) => e.currentTarget.form?.requestSubmit()}
	>
		<option value="all">All roles</option>
		{#each roles as r (r)}
			<option value={r}>{roleLabels[r]}</option>
		{/each}
	</select>
	<select
		class="border border-zinc-800 bg-zinc-950 px-2 py-1.5 text-xs text-zinc-300 outline-none focus:border-zinc-600"
		name="banned"
		value={banned}
		onchange={(e) => e.currentTarget.form?.requestSubmit()}
	>
		<option value="all">Any status</option>
		<option value="not_banned">Not banned</option>
		<option value="banned">Banned</option>
	</select>
	<button class="btn cursor-pointer btn-secondary text-xs">Search</button>
</form>

<Table.Root class="w-full border border-zinc-800">
	<Table.Header>
		<Table.Row class="border-b border-zinc-800 bg-zinc-900">
			<Table.Head
				class="border-r border-zinc-800 px-4 py-2.5 text-xs font-medium tracking-widest text-zinc-500 uppercase"
			>
				User
			</Table.Head>
			<Table.Head
				class="w-48 border-r border-zinc-800 px-4 py-2.5 text-xs font-medium tracking-widest text-zinc-500 uppercase"
			>
				Discord ID
			</Table.Head>
			<Table.Head
				class="w-36 border-r border-zinc-800 px-4 py-2.5 text-xs font-medium tracking-widest text-zinc-500 uppercase"
			>
				Role
			</Table.Head>
			<Table.Head
				class="w-32 border-r border-zinc-800 px-4 py-2.5 text-xs font-medium tracking-widest text-zinc-500 uppercase"
			>
				Joined
			</Table.Head>
			<Table.Head
				class="w-28 border-r border-zinc-800 px-4 py-2.5 text-center text-xs font-medium tracking-widest text-zinc-500 uppercase"
			>
				URLs
			</Table.Head>
			<Table.Head
				class="w-36 px-4 py-2.5 text-center text-xs font-medium tracking-widest text-zinc-500 uppercase"
			>
				Actions
			</Table.Head>
		</Table.Row>
	</Table.Header>
	<Table.Body>
		{#each result.users as user (user.id)}
			{@const isSelf = user.id === data.adminId}
			<Table.Row
				class="border-b border-zinc-800 bg-zinc-950 transition-colors last:border-b-0 hover:bg-zinc-900"
			>
				<Table.Cell class="border-r border-zinc-800 px-4 py-2.5 text-xs">
					<div class="flex items-center gap-2">
						<span class="text-zinc-200">{user.discordUsername}</span>
						{#if isSelf}
							<span class="text-zinc-600">(you)</span>
						{/if}
						<UserBadges isBanned={user.isBanned} />
					</div>
				</Table.Cell>
				<Table.Cell class="border-r border-zinc-800 px-4 py-2.5 text-xs text-zinc-500">
					{user.discordId}
				</Table.Cell>
				<Table.Cell class="border-r border-zinc-800 px-4 py-2.5 text-xs">
					<Select.Root
						type="single"
						items={roles.map((r) => ({ value: r, label: roleLabels[r] }))}
						bind:value={() => user.role, (value) => changeRole(user, value)}
						disabled={isSelf}
					>
						<Select.Trigger
							class="flex w-full cursor-pointer items-center justify-between border border-zinc-800 bg-zinc-950 px-2 py-1 text-xs text-zinc-300 transition-colors hover:border-zinc-600 disabled:cursor-not-allowed disabled:opacity-40"
							title={isSelf ? 'You cannot change your own role' : undefined}
						>
							{roleLabels[user.role]}
							<span class="text-zinc-600">▾</span>
						</Select.Trigger>
						<Select.Portal>
							<Select.Content
								class="z-20 w-(--bits-select-anchor-width) border border-zinc-800 bg-zinc-950 shadow-2xl shadow-black/60"
								sideOffset={4}
							>
								<Select.Viewport>
									{#each roles as r (r)}
										<Select.Item
											value={r}
											label={roleLabels[r]}
											class="cursor-pointer px-2 py-1.5 text-xs text-zinc-300 data-highlighted:bg-zinc-900 data-highlighted:text-zinc-100 data-selected:text-green-400"
										>
											{roleLabels[r]}
										</Select.Item>
									{/each}
								</Select.Viewport>
							</Select.Content>
						</Select.Portal>
					</Select.Root>
				</Table.Cell>
				<Table.Cell class="border-r border-zinc-800 px-4 py-2.5 text-xs text-zinc-500">
					<Tooltip text={user.createdAt.toLocaleString()}>
						{fromNow(user.createdAt)}
					</Tooltip>
				</Table.Cell>
				<Table.Cell class="border-r border-zinc-800 px-4 py-2.5 text-center text-xs text-zinc-400">
					<Tooltip text={`${user.activeUrls} active, ${user.totalUrls} total`}>
						{user.activeUrls} / {user.totalUrls}
					</Tooltip>
				</Table.Cell>
				<Table.Cell class="px-4 py-2.5">
					<div class="flex items-center justify-center gap-1">
						<a
							href={resolve(`/admin?user=${user.id}&status=all`)}
							class="btn h-7 btn-secondary px-2 text-xs whitespace-nowrap"
						>
							View URLs
						</a>
						{#if !isSelf && user.role !== 'admin'}
							{#if user.isBanned}
								<button
									type="button"
									onclick={() => unban(user)}
									class="btn h-7 cursor-pointer btn-secondary px-2 text-xs"
								>
									Unban
								</button>
							{:else}
								<button
									type="button"
									title="Ban user"
									onclick={() => ban(user)}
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
				<Table.Cell colspan={6} class="px-4 py-8 text-center text-xs text-zinc-600">
					No users match these filters.
				</Table.Cell>
			</Table.Row>
		{/each}
	</Table.Body>
</Table.Root>

<div class="mt-4 flex items-center justify-between text-xs text-zinc-500">
	<span>
		{#if result.total > 0}
			{offset + 1}–{Math.min(offset + limit, result.total)} of {result.total}
		{/if}
	</span>
	<div class="flex gap-1">
		{#if offset > 0}
			<a
				href={resolve(
					`/admin/users?${withParams({ offset: String(Math.max(0, offset - limit)) })}`
				)}
				class="btn btn-secondary text-xs"
			>
				Previous
			</a>
		{/if}
		{#if offset + limit < result.total}
			<a
				href={resolve(`/admin/users?${withParams({ offset: String(offset + limit) })}`)}
				class="btn btn-secondary text-xs"
			>
				Next
			</a>
		{/if}
	</div>
</div>
