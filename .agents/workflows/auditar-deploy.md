---
description: Checklist determinístico de auditoria pós-alteração e pós-deploy FCIA
---

# Workflow: Auditar Deploy FCIA

Execute esta checklist determinística antes e depois de publicar qualquer atualização na Vercel:

1. **Typecheck e Build Local**
   - Execute `npx tsc --noEmit` (zero erros de tipo).
   - Execute `npm run build` (zero erros de bundle Vite / Nitro).

2. **Auditoria `.env` vs Vercel (`Production`)**
   - Compare as chaves do `.env` / `.env.example` local com `vercel env ls --environment production`.
   - Garanta que `VITE_*` / `PUBLIC_SITE_URL` usam `--no-sensitive` e chaves privadas (`SUPABASE_SERVICE_ROLE_KEY`, `ASAAS_API_KEY`, `ASAAS_WEBHOOK_TOKEN`) usam `--sensitive`.
   - Confirme via `git status -s` e `git ls-files` que nenhum `.env`, `.env.local`, `*dump*.json` ou backup está rastreado.

3. **Commit e Push na `main`**
   - Faça `git add` apenas dos arquivos intencionais, `git commit` e `git push origin main`.
   - Publique ou confira o deploy em produção (`vercel --prod` quando necessário).

4. **Validação HTTP e Integrações em Produção**
   - Confirme `HTTP 200` na URL principal (`https://<projeto>.vercel.app`) e rotas públicas.
   - Confirme `GET https://fcia-webhook-hub.vercel.app/api/health` com `"configured": true` na rota do SaaS.
   - Valide endpoint webhook (`401` sem `asaas-access-token`, `200` com token pareado) e RLS ativo (`ENABLE` + `FORCE ROW LEVEL SECURITY`) em 100% das tabelas `public`.
