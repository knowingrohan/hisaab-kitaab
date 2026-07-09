export function EmptyState({ title, body }: { title: string; body: string }) {
  return (
    <div className="rounded-lg border border-dashed border-[#E2E4E9] bg-white px-4 py-8 text-center">
      <p className="font-medium text-[#1A1C1C]">{title}</p>
      <p className="mt-1 text-sm text-[#5D5F5F]">{body}</p>
    </div>
  );
}
