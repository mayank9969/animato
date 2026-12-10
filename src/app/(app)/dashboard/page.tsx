import { requireStaff } from "@/lib/auth";
import { DashboardView } from "@/components/views";

export default async function Page() {
  return <DashboardView user={await requireStaff()} mode="staff" />;
}
