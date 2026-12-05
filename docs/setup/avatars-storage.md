# Profile photos: the `avatars` bucket (dashboard steps)

Why here and not in migration 0007: the SQL Editor's role doesn't own
`storage.objects` (pre-check 13, row 5 = false, 2026-11-23), so it can't add
policies there. The dashboard can. Do these steps once, **after 0007 is
applied** (two policies call `private.is_banned`, which 0007 creates), then
run the read-only query `supabase/queries/16_verify_avatars_storage.sql`.

What it gives: one public bucket, `avatars`, where each signed-in user can
read, upload, replace and delete files only in their own folder
`avatars/<user id>/`, and a banned user can't upload or replace. Photos are
readable by anyone who has the URL, through every download endpoint (the
path holds the user id, which signed-in users already see); the SELECT
policy only stops listing other users' folders. Checked by rls_check
2026-11-24: listing, upload, overwrite, move, copy and delete in another
user's folder are refused.

## 1. Create the bucket

1. Supabase dashboard → your SureSeat project → **Storage** (left sidebar).
2. Click **New bucket**.
3. **Name of bucket**: `avatars`
4. **Public bucket**: on.
5. Open **Additional configuration**:
   - **Restrict file upload size for bucket**: on → `2` and unit **MB**.
   - **Allowed MIME types**: `image/jpeg, image/png, image/webp`
6. Click **Save** (or **Create**).

## 2. Add the four policies

1. Still in **Storage**, open **Policies** (left sidebar, under Configuration).
2. Find the **avatars** section and click **New policy** next to it.
3. Choose **For full customization** (create a policy from scratch).
4. Fill in the form with one block below, click **Review**, check the SQL
   (see "On the review screen"), then **Save policy**.
5. Repeat **New policy** for the next block (four in total).

For every policy:
- **Target roles**: `authenticated` only (not the default "all (public) roles").
- **Policy definition**: delete whatever the box already holds (the editor
  pre-fills `bucket_id = 'avatars'`) and paste the expression exactly (one
  line). SELECT, INSERT and DELETE show one box; **UPDATE shows two boxes
  (USING and WITH CHECK) and both need the rule** (policy 3).

### Policy 1
- **Policy name**: `avatars: owner reads own folder`
- **Allowed operation**: `SELECT` only
- **Policy definition**:

```sql
bucket_id = 'avatars' and (storage.foldername(name))[1] = (select auth.uid())::text
```

### Policy 2
- **Policy name**: `avatars: owner uploads to own folder`
- **Allowed operation**: `INSERT` only
- **Policy definition**:

```sql
bucket_id = 'avatars' and (storage.foldername(name))[1] = (select auth.uid())::text and not private.is_banned((select auth.uid()))
```

### Policy 3
- **Policy name**: `avatars: owner replaces own files`
- **Allowed operation**: `UPDATE` only
- The editor shows **two boxes**. Fill both; neither may keep only the
  pre-filled `bucket_id = 'avatars'`.
- **USING** (which existing files the user may change: only their own):

```sql
bucket_id = 'avatars' and (storage.foldername(name))[1] = (select auth.uid())::text
```

- **WITH CHECK** (what the changed file may become: still in their own
  folder, and not while banned):

```sql
bucket_id = 'avatars' and (storage.foldername(name))[1] = (select auth.uid())::text and not private.is_banned((select auth.uid()))
```

Why both: with only `bucket_id = 'avatars'` in USING, a user could change
*another* user's file, for example move it out of that user's folder into
their own (the move is an UPDATE of the file's name, and WITH CHECK only
looks at the new name). Found on 2026-11-23 and fixed by hand; query 16 and
`tool/rls_check.dart` (Storage section) now check for it.

### Policy 4
- **Policy name**: `avatars: owner removes own files`
- **Allowed operation**: `DELETE` only
- **Policy definition**:

```sql
bucket_id = 'avatars' and (storage.foldername(name))[1] = (select auth.uid())::text
```

### On the review screen

The generated SQL should read, for policy 1 (the others alike):

```sql
CREATE POLICY "avatars: owner reads own folder ..." ON storage.objects
FOR SELECT TO authenticated USING (bucket_id = 'avatars' and ...);
```

- `ON storage.objects`, the one operation you chose, `TO authenticated`.
- INSERT puts the expression in `WITH CHECK (...)`; SELECT and DELETE in
  `USING (...)`; UPDATE has both `USING (...)` and `WITH CHECK (...)`, each
  with the own-folder rule, and `WITH CHECK` also with
  `not private.is_banned(...)`.
- The dashboard may add a few characters to the end of the name (for example
  `avatars: owner reads own folder 1oj01fe_0`). That's fine: query 16
  matches the start of the name.

If **Save policy** shows an error mentioning `private.is_banned`, 0007 isn't
applied yet: apply it first, then add policies 2 and 3 again.

## 3. Check

Run `supabase/queries/16_verify_avatars_storage.sql` (read-only) and send me
the rows. Every row's value should equal its expected column. It checks each
policy's USING and WITH CHECK separately. `dart run tool/rls_check.dart`
then tries the rules for real (another user's folder: read, upload,
overwrite, move, copy, delete; a banned user's upload).

## 4. Demo accounts can't upload (after migration 0009)

Migration 0009 creates `private.is_demo(uuid)` (callable by `authenticated`,
like `private.is_banned`). The demo account's password ships in the app, so
its photo upload is closed on the server too, not only hidden in the app.
Two policies change; SELECT and DELETE stay as they are.

1. Storage → **Policies** → **avatars** section.
2. Policy **avatars: owner uploads to own folder…** (INSERT) → ⋯ → **Edit**.
   Replace the whole **Policy definition** with this one line:

```sql
bucket_id = 'avatars' and (storage.foldername(name))[1] = (select auth.uid())::text and not private.is_banned((select auth.uid())) and not private.is_demo((select auth.uid()))
```

   **Review** → the SQL reads `FOR INSERT TO authenticated WITH CHECK (...)`
   with both `not private.is_banned` and `not private.is_demo` → **Save policy**.
3. Policy **avatars: owner replaces own files…** (UPDATE) → ⋯ → **Edit**.
   Leave the **USING** box as it is (own folder). Replace the whole
   **WITH CHECK** box with the same line:

```sql
bucket_id = 'avatars' and (storage.foldername(name))[1] = (select auth.uid())::text and not private.is_banned((select auth.uid())) and not private.is_demo((select auth.uid()))
```

   **Review** → `FOR UPDATE TO authenticated USING (...) WITH CHECK (...)`
   → **Save policy**.
4. Run `supabase/queries/16_verify_avatars_storage.sql` (still all rows as
   expected: the extra condition only narrows) and row 15 of
   `supabase/queries/20_verify_0009.sql` (`2 of 2`).

If **Save policy** mentions `private.is_demo`, 0009 isn't applied yet.

## Undo

Storage → Policies → avatars: delete the four policies (⋯ → Delete). Then
Storage → avatars → ⋯ → **Empty bucket**, then **Delete bucket**. Do the
policies first if 0007 is ever rolled back (query 15 drops
`private.is_banned`, which policies 2 and 3 use). If 0009 is rolled back,
first put policies 2 and 3 back to their section 2 text (they call
`private.is_demo`).
