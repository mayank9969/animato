import { requireClient } from "@/lib/auth";
import { NotificationsView } from "@/components/views";

export default async function Page() {
  return <NotificationsView user={await requireClient()} />;
}
