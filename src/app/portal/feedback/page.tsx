import { requireClient } from "@/lib/auth";
import { FeedbackView } from "@/components/views";

export default async function Page() {
  return <FeedbackView user={await requireClient()} scope="all" />;
}
