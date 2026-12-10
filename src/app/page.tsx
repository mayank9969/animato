import { redirect } from "next/navigation";
import LandingPage from "@/landing/App";
import { getCurrentUser } from "@/lib/auth";
import { ensureSeed } from "@/lib/seed";

export default async function Home() {
  await ensureSeed();
  const u = await getCurrentUser();
  if (u) redirect(u.onboarded ? (u.accountType === "client" ? "/portal" : "/dashboard") : "/onboarding");
  return <LandingPage />;
}
