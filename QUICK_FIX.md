# ⚡ QUICK FIX - 30 Seconds

## Option 1: Cloud Console (FASTEST - 30 seconds)

1. **Click this link:** https://console.cloud.google.com/run/detail/asia-southeast1/processdocument/permissions?project=serbisu-d3fef

2. **Click "Add Principal" button**

3. **Enter:** `allUsers`

4. **Select Role:** `Cloud Run Invoker`

5. **Click "Save"**

**DONE! Test your app now!** ✅

---

## Option 2: Redeploy (2-3 minutes)

```bash
cd functions
firebase deploy --only functions:processDocument
```

Wait for: `✔ functions[processDocument(asia-southeast1)] Successful update operation.`

---

**Option 1 is faster! Just 3 clicks in the console.** 🚀
