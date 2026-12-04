<script lang="ts">
	import type { HTMLAttributes } from 'svelte/elements';

	type Props = HTMLAttributes<SVGElement> & {
		size?: string;
	};

	let { size = '24', ...rest }: Props = $props();
</script>

<svg xmlns="http://www.w3.org/2000/svg" width={size} height={size} viewBox="0 0 24 24" {...rest}>
	<path
		fill="none"
		stroke="currentColor"
		stroke-linecap="round"
		stroke-linejoin="round"
		stroke-width="2"
		d="M22 12a10 10 0 1 1-20 0a10 10 0 0 1 20 0M4.93 4.93l14.14 14.14"
	/>
</svg>
