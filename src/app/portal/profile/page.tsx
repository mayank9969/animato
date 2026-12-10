import { requireClient } from "@/lib/auth";
import { ProfileView } from "@/components/views";

export default async function Page() {
  return <ProfileView user={await requireClient()} />;
}
