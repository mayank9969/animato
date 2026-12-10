import type { ReactNode } from "react";
import { Frame } from "@/components/Frame";

export default function PortalLayout({ children }: { children: ReactNode }) {
  return <Frame mode="client">{children}</Frame>;
}
