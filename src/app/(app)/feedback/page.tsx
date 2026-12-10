import { requireStaff } from "@/lib/auth";
import { FeedbackView } from "@/components/views";

export default async function Page() {
  return <FeedbackView user={await requireStaff()} scope="workspace" />;
}
