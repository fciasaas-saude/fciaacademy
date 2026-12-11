---
description: Checklist padrão para subir um novo SaaS / Cliente FCIA fora do Lovable
---

# Workflow: Novo Cliente / SaaS FCIA

1. **Repositório & Starter**
   - Clone `fciasaas-saude/fcia-saas-starter` e configure `.env` baseado em `.env.example`.
   - Defina `PUBLIC_SITE_URL`, `VITE_PUBLIC_SITE_URL` e `VITE_SAAS_PREFIX` exclusivos (ex.: `meuapp:`).

2. **Supabase Externo Dedicado**
   - Crie/vincule o projeto Supabase da conta FCIA correspondente.
   - Aplique migrations com `ENABLE` + `FORCE ROW LEVEL SECURITY` em 100% das tabelas `public`.
   - Instale as RPCs de monitoramento `public.keep_alive()` e `public.zord_telemetry()`.
   - Configure Auth (`SITE_URL` e `URI_ALLOW_LIST`) apontando para `https://<meuapp>.vercel.app/**`.

3. **Pareamento Financeiro (`Asaas` + `fcia-webhook-hub`)**
   - Gere um token pareado exclusivo `fcia_<prefix>_<hex32>` e salve no `_Obsidian-Vault/Cofre Credenciais - Asaas e Hub FCIA.md`.
   - Envie sempre `externalReference: "<prefix>:<userId>:<productSlug>"` na criação de cobranças.
   - Registre `<PREFIX>_WEBHOOK_URL` e `<PREFIX>_WEBHOOK_TOKEN` no `fcia-webhook-hub` e adicione o prefixo em `api/_routes.js`.

4. **Deploy Vercel & Smoke Test**
   - Configure as variáveis em Production na Vercel (`vercel env add ... --environment production`), distinguindo `--no-sensitive` para `VITE_*` e `--sensitive` para chaves server-side.
   - Publique em produção e valide `.github/workflows/smoke-test.yml` + entrada em `fcia-keep-alive/saas-registry.json`.
