import Link from "next/link";
import { btnCls } from "@/lib/ui";

export default function NotFound() {
  return (
    <div className="flex min-h-screen flex-col items-center justify-center px-6 text-center">
      <p className="text-sm font-medium text-accent">404</p>
      <h1 className="mt-2 text-2xl font-semibold">We couldn&apos;t find that page</h1>
      <p className="mt-2 max-w-sm text-sm text-muted">It may not exist, or you may not have access to it.</p>
      <Link href="/" className={btnCls("primary") + " mt-6"}>Back to Draftly</Link>
    </div>
  );
}
