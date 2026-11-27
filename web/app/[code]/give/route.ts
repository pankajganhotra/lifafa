import { NextResponse, type NextRequest } from "next/server";
import { DEMO_CODE } from "@/lib/snapshot";

// Guest "I've paid": forwarded to the pledge Cloud Function, which validates, rate-limits and
// notifies the couple. The page never writes to the database itself.
export async function POST(req: NextRequest, ctx: RouteContext<"/[code]/give">) {
  const { code } = await ctx.params;
  const body = (await req.json().catch(() => null)) as Record<string, unknown> | null;
  if (!body) return NextResponse.json({ error: "Bad request" }, { status: 400 });
  const url = process.env.PLEDGE_URL;
  if (!url) {
    if (code.toUpperCase() === DEMO_CODE) return NextResponse.json({ ok: true, demo: true });
    return NextResponse.json({ error: "Not connected yet" }, { status: 503 });
  }
  const ip = req.headers.get("x-forwarded-for")?.split(",")[0]?.trim() ?? "unknown";
  const res = await fetch(url, {
    method: "POST",
    headers: { "content-type": "application/json", "x-guest-ip": ip },
    body: JSON.stringify({ ...body, shareCode: code }),
  });
  return NextResponse.json(await res.json().catch(() => ({})), { status: res.status });
}
