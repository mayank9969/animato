import type { ReactNode } from "react";
import { Frame } from "@/components/Frame";

export default function AppLayout({ children }: { children: ReactNode }) {
  return <Frame mode="staff">{children}</Frame>;
}
