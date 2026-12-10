import { requireClient } from "@/lib/auth";
import { DashboardView } from "@/components/views";

export default async function Page() {
  return <DashboardView user={await requireClient()} mode="client" />;
}
