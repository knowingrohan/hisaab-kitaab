function Block({ className = "" }: { className?: string }) {
  return <div className={`animate-pulse rounded-lg bg-[#E2E4E9] ${className}`} />;
}

export function StatCardSkeleton() {
  return (
    <div className="rounded-lg border border-[#E2E4E9] bg-white p-4">
      <Block className="h-3 w-24" />
      <Block className="mt-3 h-6 w-16" />
    </div>
  );
}

export function TableSkeleton({ rows = 6 }: { rows?: number }) {
  return (
    <div className="overflow-hidden rounded-lg border border-[#E2E4E9] bg-white">
      <div className="border-b border-[#E2E4E9] p-4">
        <Block className="h-4 w-40" />
      </div>
      <div className="divide-y divide-[#E2E4E9]">
        {Array.from({ length: rows }).map((_, index) => (
          <div key={index} className="flex items-center justify-between px-4 py-4">
            <Block className="h-4 w-1/3" />
            <Block className="h-4 w-1/6" />
          </div>
        ))}
      </div>
    </div>
  );
}

export function DashboardSkeleton() {
  return (
    <div className="space-y-5">
      <Block className="h-6 w-56" />
      <div className="grid grid-cols-1 gap-4 sm:grid-cols-4">
        {Array.from({ length: 4 }).map((_, index) => (
          <StatCardSkeleton key={index} />
        ))}
      </div>
      <div className="grid gap-4 lg:grid-cols-2">
        <TableSkeleton rows={4} />
        <TableSkeleton rows={4} />
      </div>
    </div>
  );
}
