import { type ClassValue, clsx } from 'clsx';
import { twMerge } from 'tailwind-merge';

export function cn(...inputs: ClassValue[]) {
	return twMerge(clsx(inputs));
}

export function withSearchParams(
	current: Iterable<[string, string]>,
	changes: Record<string, string | null>
): string {
	const params = { ...Object.fromEntries(current), ...changes };
	const entries = Object.entries(params).filter((entry): entry is [string, string] => !!entry[1]);
	return new URLSearchParams(entries).toString();
}

const rtf = new Intl.RelativeTimeFormat('en', { numeric: 'auto' });

export function fromNow(date: Date): string {
	const seconds = Math.round((date.getTime() - Date.now()) / 1000);
	const units: [Intl.RelativeTimeFormatUnit, number][] = [
		['year', 60 * 60 * 24 * 365],
		['month', 60 * 60 * 24 * 30],
		['week', 60 * 60 * 24 * 7],
		['day', 60 * 60 * 24],
		['hour', 60 * 60],
		['minute', 60],
		['second', 1]
	];
	for (const [unit, threshold] of units) {
		if (Math.abs(seconds) >= threshold) return rtf.format(Math.round(seconds / threshold), unit);
	}
	return 'just now';
}

// eslint-disable-next-line @typescript-eslint/no-explicit-any
export type WithoutChild<T> = T extends { child?: any } ? Omit<T, 'child'> : T;
// eslint-disable-next-line @typescript-eslint/no-explicit-any
export type WithoutChildren<T> = T extends { children?: any } ? Omit<T, 'children'> : T;
export type WithoutChildrenOrChild<T> = WithoutChildren<WithoutChild<T>>;
export type WithElementRef<T, U extends HTMLElement = HTMLElement> = T & {
	ref?: U | null;
};
