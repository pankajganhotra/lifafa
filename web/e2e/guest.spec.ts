import { expect, test } from "@playwright/test";

const DEMO = "/lifafa/DEM0WED01";

test("shows the couple, goals as percentages and never rupee totals", async ({ page }) => {
  await page.goto(DEMO);
  await expect(page.getByRole("heading", { level: 1 })).toHaveText("Aisha & Kabir");
  await expect(page.getByText("Wedding · 14 February 2027")).toBeVisible();
  await expect(page.getByRole("progressbar", { name: "Honeymoon in Europe, 8% funded" })).toBeVisible();
  await expect(page.getByText("Fully funded")).toBeVisible();
  const goalsText = await page.locator("ul").first().innerText();
  expect(goalsText).not.toMatch(/₹/);
});

test("a fully funded goal is not offered as a choice", async ({ page }) => {
  await page.goto(DEMO);
  await expect(page.getByRole("button", { name: "A sofa we both like" })).toHaveCount(0);
});

test("phone: Pay with UPI carries the exact upi:// link", async ({ page }, info) => {
  test.skip(info.project.name !== "phone");
  await page.goto(DEMO);
  await page.getByRole("button", { name: "₹2,100" }).click();
  const pay = page.getByRole("link", { name: "Pay ₹2,100 with UPI" });
  await expect(pay).toHaveAttribute(
    "href",
    "upi://pay?pa=demo%40okaxis&pn=Kabir%20Mehta&am=2100.00&tn=Shagun%20for%20Aisha%20%26%20Kabir%20%C2%B7%20Honeymoon%20in%20Europe&cu=INR",
  );
});

test("desktop: shows a UPI QR instead of a deep link", async ({ page }, info) => {
  test.skip(info.project.name !== "desktop");
  await page.goto(DEMO);
  await expect(page.locator("svg").filter({ has: page.locator("path") }).last()).toBeVisible();
  await expect(page.getByText(/Scan with any UPI app/)).toBeVisible();
  await expect(page.getByRole("link", { name: /with UPI/ })).toHaveCount(0);
});

test("the guest's name goes into the UPI payment note", async ({ page }, info) => {
  test.skip(info.project.name !== "phone");
  await page.goto(DEMO);
  await page.getByLabel(/Your name/).fill("Sunita Aunty");
  await expect(page.getByRole("link", { name: "Pay ₹1,100 with UPI" })).toHaveAttribute("href", /tn=Shagun%20from%20Sunita%20Aunty/);
});

test("Skip leads to the thank-you page and nothing is sent anywhere", async ({ page }, info) => {
  const posts: string[] = [];
  page.on("request", (r) => { if (r.method() === "POST") posts.push(r.url()); });
  await page.goto(DEMO);
  if (info.project.name === "phone") {
    const pay = page.getByRole("link", { name: /with UPI/ });
    await pay.evaluate((a) => a.addEventListener("click", (e) => e.preventDefault())); // stay on the page, no UPI app in tests
    await pay.click();
  }
  await page.getByRole("link", { name: "Skip" }).click();
  await expect(page).toHaveURL(/\/DEM0WED01\/thanks$/);
  await expect(page.getByRole("heading", { name: "Thank you" })).toBeVisible();
  expect(posts).toEqual([]);
});

test("an unknown code gets a friendly not-found page", async ({ page }) => {
  const res = await page.goto("/lifafa/ZZZZZZZZZ");
  expect(res?.status()).toBe(404);
  await expect(page.getByRole("heading", { name: "This wishlist isn’t here" })).toBeVisible();
});

test("I've paid: asks for a name, then fakes success on the demo page (nothing is written)", async ({ page }, info) => {
  const writes: string[] = [];
  page.on("request", (r) => { if (r.url().includes("firestore.googleapis.com")) writes.push(r.url()); });
  await page.goto(DEMO);
  if (info.project.name === "phone") {
    const pay = page.getByRole("link", { name: /with UPI/ });
    await pay.evaluate((a) => a.addEventListener("click", (e) => e.preventDefault()));
    await pay.click();
  }
  const btn = page.getByRole("button", { name: /I.ve paid, let them know/ });
  await btn.click();
  await expect(page.getByText(/So they know who it.s from/)).toBeVisible();
  await page.getByLabel(/Your name/).fill("Sunita");
  await btn.click();
  await expect(page).toHaveURL(/\/thanks$/);
  expect(writes).toEqual([]);
});
