import Link from "next/link";
import { redirect } from "next/navigation";
import { AuthLayout } from "@/components/AuthLayout";
import { DemoButtons, LoginForm } from "@/components/AuthForms";
import { getCurrentUser } from "@/lib/auth";
import { ensureSeed } from "@/lib/seed";

export default async function LoginPage() {
  await ensureSeed();
  const u = await getCurrentUser();
  if (u) redirect(u.onboarded ? (u.accountType === "client" ? "/portal" : "/dashboard") : "/onboarding");
  return (
    <AuthLayout title="Welcome back" subtitle="Sign in to your Draftly workspace." footer={<>New to Draftly? <Link className="font-medium text-accent hover:underline" href="/signup">Create an account</Link></>}>
      <LoginForm />
      <div className="my-6 border-t border-line" />
      <DemoButtons />
    </AuthLayout>
  );
}
