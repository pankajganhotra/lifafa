import type { Metadata, Viewport } from "next";
import { Gloock, Hanken_Grotesk } from "next/font/google";
import "./globals.css";

const gloock = Gloock({ subsets: ["latin"], weight: "400", variable: "--font-gloock" });
const hanken = Hanken_Grotesk({ subsets: ["latin"], variable: "--font-hanken" });

export const metadata: Metadata = {
  title: "Shagun Lifafa",
  description: "Give your shagun toward something the couple is saving for.",
  robots: { index: false, follow: false },
};
export const viewport: Viewport = { themeColor: "#f6efe3" };

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en" className={`${gloock.variable} ${hanken.variable}`}>
      <body className="min-h-svh font-sans antialiased">{children}</body>
    </html>
  );
}
