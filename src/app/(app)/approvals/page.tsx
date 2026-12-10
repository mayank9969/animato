import { requireStaff } from "@/lib/auth";
import { ApprovalsView } from "@/components/views";

export default async function Page() {
  return <ApprovalsView user={await requireStaff()} scope="workspace" />;
}
