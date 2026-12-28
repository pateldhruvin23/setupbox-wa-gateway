# SetupBox WhatsApp OTP gateway (OpenWA-OTP on AWS Lightsail)

This kit adds Docker + GitHub Actions + Lightsail deployment to
[OpenWA-OTP](https://github.com/UmangSattawan/OpenWA-OTP) (MIT licence — keep
the upstream `LICENSE` and attribution). It is the gateway SetupBox v10.4
talks to; SetupBox itself only needs two env vars once this is running.

> ⚠️ **Secondary number only.** Free mode uses Baileys, the unofficial
> WhatsApp Web protocol. Ban risk is real — never pair your main/personal
> WhatsApp number. For production at scale, switch to Meta's official
> WhatsApp Cloud API (`WHATSAPP_PROVIDER=meta`).

> ⚠️ **Ephemeral storage.** Lightsail Containers storage is not persistent.
> A gateway redeploy/restart can wipe `auth_info/` (WhatsApp session) and
> `data/` (apps/API keys) → you must re-pair the secondary number and
> recreate the `setupbox` app + API key, then update SetupBox env.
> **Do not redeploy this gateway casually.**

> 💷 **Cost:** a second Lightsail Containers Micro service is about
> **+$10/month** (covered by your AWS free-plan credits for now). Together
> with `setupbox-server` that is roughly **$20/month total after credits**.

## 1. Create the gateway repo and push

On GitHub, create a new **empty** repository named
`pateldhruvin23/setupbox-wa-gateway` (no README/.gitignore — this code
already has them). Then, from the folder containing the gateway code
(upstream OpenWA-OTP + the kit files `Dockerfile`, `.dockerignore`,
`.github/workflows/docker-image.yml`, this README):

```bash
cd ~/Downloads/setupbox-wa-gateway
git init
git add .
git commit -m "SetupBox WhatsApp OTP gateway (OpenWA-OTP + Lightsail Docker)"
git branch -M main
git remote remove origin 2>/dev/null; git remote add origin https://github.com/pateldhruvin23/setupbox-wa-gateway.git
git push -u origin main
```

Check `.gitignore` covers `.env`, `auth_info/`, `data/`, `node_modules/`
before pushing — secrets and the WhatsApp session must never reach GitHub.

## 2. Make the GHCR image public

GitHub repo → **Actions** tab → wait for "Build WhatsApp gateway Docker
image" to go green. It publishes
`ghcr.io/pateldhruvin23/setupbox-wa-gateway:latest` (+ a `sha-<commit>`
rollback tag). Then GitHub profile → **Packages** →
`setupbox-wa-gateway` → Package settings → change visibility to **Public**
so Lightsail can pull it without credentials. (Public image = public code;
no secrets are baked in.)

## 3. Create the Lightsail service

AWS Console (project **setupbox**, region **eu-west-2 London**) →
Lightsail → **Containers** → Create container service:

- Power: **Micro** ($10/month), Scale: **×1**
- Name: `setupbox-wa-gateway`
- Skip example deployment, create the service, wait for **Ready**
- Create deployment:
  - Container name: `setupbox-wa-gateway`
  - Image: `ghcr.io/pateldhruvin23/setupbox-wa-gateway:latest`
  - Open port: **3000 / HTTP**
  - Environment variables:
    - `PORT=3000`
    - `NODE_ENV=production`
    - `WHATSAPP_PROVIDER=baileys`
    - `ADMIN_PASSWORD=<a strong password you choose>` — dashboard is on
      the public internet; never leave this empty, never paste it in chat
    - Optional: `JWT_SECRET=<long random string>` (if omitted it is
      auto-generated and persisted in `data/`, which is ephemeral — setting
      it keeps admin sessions valid across restarts)
    - Optional: `PUBLIC_BASE_URL=https://<gateway-domain>` once you know
      the domain, so dashboard docs/snippets show the right URL
  - Public endpoint: container `setupbox-wa-gateway`, port **3000**,
    health check path **`/health`**
- **Save and deploy**, wait for deployment **Active**

Note the service's public domain, e.g.
`setupbox-wa-gateway.<random>.eu-west-2.cs.amazonlightsail.com`.
Check `https://<gateway-domain>/health` returns `{"ok":true,...}`.

## 4. Pair the secondary WhatsApp number + create the app

1. Open `https://<gateway-domain>` and log in with your `ADMIN_PASSWORD`.
2. **Auth** tab → add a sender with your **secondary** WhatsApp number →
   it shows an **8-digit pairing code**. On that phone: WhatsApp →
   Settings → Linked devices → Link a device → "Link with phone number
   instead" → enter the code.
3. Wait until the sender shows active/ready (also visible in `/health` as
   `whatsappReady:true`).
4. **Apps** tab → create app: name `SetupBox`, slug **`setupbox`**.
   Copy the API key (`wa_live_...`) — it is shown once. Never paste it in
   chat or screenshots.

## 5. Connect SetupBox

Lightsail → `setupbox-server` → Deployments → modify/create a new
deployment from the current version, add two env vars (keep all existing
ones unchanged):

- `WA_OTP_GATEWAY_URL=https://<gateway-domain>/api/v1/apps/setupbox`
- `WA_OTP_API_KEY=wa_live_...` (the key from step 4)

**Save and deploy.** Environment changes only take effect on a new
deployment.

## 6. Verify

1. `https://setupbox-server.yfjtr8xpwn01j.eu-west-2.cs.amazonlightsail.com/api/health`
   → `whatsappOtp` shows provider `gateway`, `configured:true`, version
   10.4.0, `degraded:false`.
2. Open https://setupbox-eight.vercel.app/login → **WhatsApp OTP** tab →
   enter your own number → code should arrive on WhatsApp → enter it →
   logged in.
3. If sending fails, check gateway `/health` (`whatsappReady`), the
   gateway dashboard logs, and that the sender number is still paired —
   a gateway restart means re-pair + recreate app/key (see warning above).

## Local run (optional, for testing)

Requires Node.js 20+ and pnpm:

```bash
pnpm install
cp .env.example .env   # set ADMIN_PASSWORD etc. in .env
pnpm build && pnpm start
# open http://localhost:3000
```
