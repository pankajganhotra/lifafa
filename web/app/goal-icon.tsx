const paths: Record<string, string> = {
  plane: "M2.5 12.5 21 4l-6.5 17-3-7.5-9-1Z",
  home: "M3 11 12 4l9 7M5 10v10h14V10M10 20v-6h4v6",
  sofa: "M4 11V8a2 2 0 0 1 2-2h12a2 2 0 0 1 2 2v3M3 11h18v6H3zM5 17v2M19 17v2",
  car: "M3 16v-3l2-5h14l2 5v3H3ZM6 16v2M18 16v2M7 12h0M17 12h0",
  gift: "M3 9h18v4H3zM5 13v8h14v-8M12 9v12M12 9c-2-4-6-4-6-1s6 1 6 1Zm0 0c2-4 6-4 6-1s-6 1-6 1Z",
};

export function GoalIcon({ name }: { name: string }) {
  return (
    <svg viewBox="0 0 24 24" aria-hidden className="size-6 fill-none stroke-current" strokeWidth={1.5} strokeLinecap="round" strokeLinejoin="round">
      <path d={paths[name] ?? paths.gift} />
    </svg>
  );
}
