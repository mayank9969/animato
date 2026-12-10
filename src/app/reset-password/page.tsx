import Link from "next/link";
import { AuthLayout } from "@/components/AuthLayout";
import { ResetForm } from "@/components/AuthForms";

export default async function ResetPasswordPage({ searchParams }: { searchParams: Promise<{ token?: string }> }) {
  const { token } = await searchParams;
  return (
    <AuthLayout title="Choose a new password" footer={<Link className="font-medium text-accent hover:underline" href="/login">Back to sign in</Link>}>
      {token ? <ResetForm token={token} /> : <p className="text-sm text-muted">This reset link is missing its token. <Link className="text-accent underline" href="/forgot-password">Request a new link</Link>.</p>}
    </AuthLayout>
  );
}
