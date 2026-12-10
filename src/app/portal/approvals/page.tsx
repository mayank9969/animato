import { requireClient } from "@/lib/auth";
import { ApprovalsView } from "@/components/views";

export default async function Page() {
  return <ApprovalsView user={await requireClient()} scope="all" />;
}
