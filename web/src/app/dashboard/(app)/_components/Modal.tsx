"use client";

import { useEffect, useRef } from "react";

export function Modal({
  open,
  onClose,
  title,
  children,
}: {
  open: boolean;
  onClose: () => void;
  title: string;
  children: React.ReactNode;
}) {
  const ref = useRef<HTMLDialogElement>(null);

  useEffect(() => {
    const dialog = ref.current;
    if (!dialog) return;
    if (open && !dialog.open) dialog.showModal();
    if (!open && dialog.open) dialog.close();
  }, [open]);

  return (
    <dialog
      ref={ref}
      onClose={onClose}
      onCancel={onClose}
      className="w-full max-w-lg rounded-xl border border-[#E2E4E9] bg-white p-0 backdrop:bg-black/40"
    >
      <div className="flex items-center justify-between border-b border-[#E2E4E9] px-5 py-4">
        <h2 className="font-semibold text-[#1A1C1C]">{title}</h2>
        <button
          onClick={onClose}
          aria-label="Close"
          className="rounded-md px-2 py-1 text-[#5D5F5F] hover:bg-[#F0F2F5]"
        >
          ✕
        </button>
      </div>
      <div className="p-5">{children}</div>
    </dialog>
  );
}
