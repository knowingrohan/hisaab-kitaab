import { TableSkeleton } from "../_components/Skeleton";

export default function Loading() {
  return (
    <div className="space-y-5">
      <TableSkeleton rows={4} />
      <TableSkeleton rows={3} />
    </div>
  );
}
