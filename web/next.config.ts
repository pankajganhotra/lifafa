import type { NextConfig } from "next";

// Served at www.thevibecoder.co.in/lifafa/<code>: apps-infra proxies /lifafa/* to this project.
const config: NextConfig = { reactStrictMode: true, basePath: "/lifafa" };
export default config;
