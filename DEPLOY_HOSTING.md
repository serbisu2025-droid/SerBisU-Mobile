# Deploy SerBisU Admin and SerBisU Landing Page

Both are **Next.js** apps deployed to **Firebase Hosting** (with Firebase’s Next.js support). Each has its own `firebase.json` and must be deployed from its own folder.

The error **"Could not find the next executable"** means dependencies are not installed in that project. Install them with `npm install` before deploying.

---

## 1. Deploy SerBisU Admin

From a terminal:

```bash
cd "SerBisU Admin"

# Install dependencies (required before first deploy and after pulling changes)
npm install

# Deploy to Firebase Hosting (site: serbisuadmin)
firebase deploy --only hosting
```

- **Hosting site:** `serbisuadmin`  
- **Firebase project:** `serbisu-d3fef`

---

## 2. Deploy SerBisU Landing Page

From a terminal:

```bash
cd "SerBisU Landing Page"

# Install dependencies (required before first deploy and after pulling changes)
npm install

# Deploy to Firebase Hosting (site: serbisuofficial)
firebase deploy --only hosting
```

- **Hosting site:** `serbisuofficial`  
- **Firebase project:** `serbisu-d3fef`

---

## One-time setup (if needed)

- **Node.js:** Ensure Node.js (v18+) is installed (`node -v`).
- **Firebase CLI:** Log in and select project:
  ```bash
  firebase login
  firebase use serbisu-d3fef
  ```
- **Env (Admin):** Copy `SerBisU Admin/.env.local.example` to `.env.local` and fill in values before building.

---

## Deploy both in sequence (PowerShell)

From the repo root (`serbisu`):

```powershell
cd "SerBisU Admin"
npm install
firebase deploy --only hosting

cd "..\SerBisU Landing Page"
npm install
firebase deploy --only hosting
```

---

## Troubleshooting

| Issue | Fix |
|--------|-----|
| **Could not find the next executable** | Run `npm install` in that project folder, then deploy again. |
| **Build fails** | Run `npm run build` locally in that folder and fix any errors before deploying. |
| **Wrong Firebase project** | In that folder run `firebase use serbisu-d3fef` (or your project ID). |
