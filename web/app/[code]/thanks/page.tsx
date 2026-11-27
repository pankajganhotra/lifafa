import { notFound } from "next/navigation";
import { getSnapshot } from "@/lib/snapshot";

export default async function Thanks(props: PageProps<"/[code]/thanks">) {
  const snap = await getSnapshot((await props.params).code);
  if (!snap) notFound();
  return (
    <main className="mx-auto flex min-h-svh max-w-md flex-col justify-center px-6 text-center">
      <h1 className="font-display text-5xl leading-tight">Thank you</h1>
      {snap.thankYou && <p className="mt-6 text-xl leading-8">&ldquo;{snap.thankYou}&rdquo;</p>}
      <p className="mt-3 text-ink-soft">{snap.coupleNames}</p>
      <p className="mt-10 text-sm leading-6 text-ink-soft">
        They&rsquo;ll see your name and blessing once they match your payment in their UPI app.
      </p>
    </main>
  );
}
