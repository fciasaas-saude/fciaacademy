---
description: Checklist completo para subir um novo SaaS / Cliente FCIA fora do Lovable
---

# Workflow: Novo Cliente / SaaS FCIA

1. **Clonar Starter Oficial**
   - Clone `https://github.com/fciasaas-saude/fcia-saas-starter` para `C:\Users\ACER\Documents\Projetos\<novo-saas>`.
   - Crie o repositório privado no GitHub (`gh repo create <novo-saas> --private`).
   - Copie `.env.example` para `.env` e garanta `.gitignore` blindado contra `.env*`, `*dump*.json` e `scripts/migration/`.

2. **Criar Projeto Supabase Externo & SQL/RLS Base**
   - Crie/vincule o projeto Supabase dedicado na conta FCIA correspondente.
   - Aplique o schema SQL base (`profiles`, `user_roles`, tabelas de billing) com `ENABLE` + `FORCE ROW LEVEL SECURITY` em 100% das tabelas `public`.
   - Instale as RPCs `public.keep_alive()` e `public.zord_telemetry()`.
   - Configure Auth (`SITE_URL` e `URI_ALLOW_LIST` com `https://<novo-saas>.vercel.app/**`).

3. **Configurar PWA Android-First & Design System**
   - Atualize `public/manifest.webmanifest` (`name`, `short_name`, `display: "standalone"`, `theme_color: "#070C1B"`, ícones).
   - Escolha o tema apropriado: **Modo A** (operação leve) ou **Modo B** (Navy `#070C1B` + Gold `#D4AF37` + `GlassCard3D`).

4. **Registrar Prefixo no `fcia-webhook-hub` & Deploy Vercel**
   - Gere token exclusivo `fcia_<prefix>_<hex32>` e salve no `_Obsidian-Vault/Cofre Credenciais - Asaas e Hub FCIA.md`.
   - Cadastre `<PREFIX>_WEBHOOK_URL` e `<PREFIX>_WEBHOOK_TOKEN` no `fcia-webhook-hub` (`api/_routes.js` + Vercel Production env + `vercel redeploy`) e valide `externalReference: "<prefix>:<userId>:<slug>"`.
   - Configure env vars do novo SaaS na Vercel Production e faça deploy (`vercel --prod`).

5. **Adicionar Target no `fcia-keep-alive` & Documentar**
   - Adicione a entrada em `fcia-keep-alive/saas-registry.json` (`vercel_url` + `supabase_target_name`), configure o secret JSON com `url`, `key` e `service_key` e valide `workflow_dispatch`.
   - Atualize `_Obsidian-Vault/Projetos/`.
