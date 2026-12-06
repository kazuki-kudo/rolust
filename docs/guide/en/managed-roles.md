# Managed roles

**English** | [日本語](../managed-roles.md)

## Managed roles are narrowed down by IAM role tags

The scope in which the execution roles of the apply / diff Lambdas have `iam:GetRole` / `iam:UpdateAssumeRolePolicy` is narrowed down by **a tag on the role**.

```
Resource:  arn:aws:iam::<account>:role/*
Condition: StringEquals { "aws:ResourceTag/<managed_tag_key>": "<managed_tag_value>" }
```

**Do not look only at `Resource` being `role/*` and read it as "the narrowing does not work".** The effective narrowing is done by `Condition`. With the tag approach, it is impossible in principle to narrow `Resource` first (a tag is not known until it is read), so this form is correct.

| Variable | Default |
|---|---|
| `managed_tag_key` | `rolust:managed` |
| `managed_tag_value` | `true` |

The same values are passed to Lambda as the environment variables `ROLUST_MANAGED_TAG_KEY` / `ROLUST_MANAGED_TAG_VALUE`, and **are also used to validate the input of role registration (screen 2)**. The tag is missing, the value is different, the role does not exist, the target is one of Rolust's own execution roles (added on 2026-10-24) — in every case, registration returns `400` at that point, and the modal shows what the problem is and how to fix it. You do not first find out with `AccessDenied` after going all the way to the apply.

The registration screen shows the tag the target role needs before you submit. However, **the screen cannot judge in advance whether it passes**. The tag exists only on the role in AWS, and it cannot be determined from the role name. The server makes the judgment with `iam:ListRoleTags`.

### Tagging the target role

```bash
# Tag the role you want to register (the operator's work)
aws iam tag-role --role-name <role-name> --tags Key=rolust:managed,Value=true

# Check that the tag is there
aws iam list-role-tags --role-name <role-name>
```

You can check the current tag and the allowed scope after the apply (run from the root of the extracted directory).

```bash
terraform -chdir=infra output -raw managed_role_tag        # => rolust:managed=true
terraform -chdir=infra output -raw managed_role_arn_scope  # => arn:aws:iam::<account>:role/*
```

You can also read the tag from the API (it is the same value that is included in the body of the 400 returned by the registration check).

```bash
curl -u <user>:<password> https://<distribution-domain>/api/config
# => {"managedTagKey":"rolust:managed","managedTagValue":"true"}
```

**The constraints that this approach brings:**

- **Managed roles are added and removed outside Terraform.** The operator attaches the tag, and Rolust does not have `iam:TagRole`. So an increase in managed roles appears neither in `terraform plan` nor in `plan-guard` in CI. **The point of control moves to who can have `iam:TagRole`.**
- **Removing the tag takes a role out of management.** Conversely, anyone who can attach the tag can make any role in the account a role managed by Rolust. The strength of this approach depends on how `iam:TagRole` is handed out.
- Matching is an **exact match** by `StringEquals`. `rolust:managed=True` does not match `rolust:managed=true`.
- **One structural layer of defense that the prefix approach had is lost.** The previous default `RolustManaged-` started with an uppercase letter, and `project_name` is constrained to start with a lowercase letter, so it could **in principle** never prefix-match Rolust's own execution roles. A tag can be attached to any role, so this layer does not exist. The only remaining defense is the explicit Deny of `DenySelfEscalation` (`infra/lambda.tf`), which is **a single-layer last line of defense**. `iam:UpdateAssumeRolePolicy` on the 5 IAM roles that Rolust creates (the Lambda execution roles `rolust-crud-exec` / `rolust-diff-exec` / `rolust-apply-exec` / `rolust-edge-auth-exec`, and the API Gateway service role `rolust-apigw-logs`) is explicitly denied. `rolust-apigw-logs` is a role assumed by the API Gateway service, not by Rolust's code, but every role that Rolust creates is uniformly a target of the Deny (so that, even if the managed tag is attached by mistake, the trust policy cannot be rewritten through Rolust). **These 5 roles also cannot be registered from screen 2** (added on 2026-10-24. The same list is passed to Lambda as the environment variable `ROLUST_SELF_ROLE_ARNS`, and registration returns `400` at that point). With only the Deny, if the managed tag were attached by mistake, you would go as far as registration and a request, and then get `AccessDenied` at the apply.
- **The CRUD Lambda can list the tags of every role in the account.** To make the registration check (`iam:ListRoleTags`) work, it has `Resource: role/*` without a condition. It is read-only and has no ability to change the state of AWS, but it does give reconnaissance information that includes the roles of unrelated systems. This is an accepted risk (recorded in `crud_iam_read_tags` in `infra/lambda.tf`). Also, at role registration, it can read the trust policy of a role with the managed tag (`iam:GetRole`. The same scope as the Diff Lambda. `crud_iam_read_trust` in `infra/lambda.tf`).
- **The existence of the role is checked at registration.** A role that does not exist cannot be registered. Rolust does not check that users exist, but it does check that roles exist at registration, because the tag exists only in AWS and cannot be judged without reading it.

**The remaining consequence:** within the tagged scope, **anyone who can reach the console can rewrite the trust policy of any role in that scope.** The strength of the console's defense (Basic authentication) is directly the strength of the defense of the permission to modify the trust policies of tagged roles. Given that this is a poc, **we do not recommend introducing it into a production account.**

## A trust policy cannot be made "empty" — a placeholder is inserted automatically

An IAM trust policy cannot express "empty". At least one `Statement` is required, `Principal` must also be non-empty, and an IAM user ARN in `Principal.AWS` is **checked for existence when it is written**.

So if you **remove the last entry** from a role that consists only of principals that Rolust manages, the `Statement` would be 0 entries as it is, and the apply would fail with `MalformedPolicyDocumentException`. To avoid this, Rolust automatically inserts the following Statement.

```json
{
  "Sid": "RolustPlaceholder",
  "Effect": "Allow",
  "Principal": { "AWS": "arn:aws:iam::<account-id>:root" },
  "Action": "sts:AssumeRole",
  "Condition": { "DateLessThan": { "aws:CurrentTime": "1970-01-01T00:00:00Z" } }
}
```

The condition is permanently false, so **no one can assume this role**. The root is used as the principal because, since IAM checks existence, it is the only choice that always exists. As long as the condition is false, no permission is given to the root.

It is important that it is not `Effect: Deny`. An explicit Deny **wins over** an Allow that Rolust adds later, so a Deny placeholder would make the role permanently impossible to assume.

The placeholder is inserted and removed as follows.

- **It is inserted only when `Statement` would become 0 entries.** If unmanaged Statements (such as service principals) remain, IAM accepts the document, so it is not inserted.
- **When a request that adds users is applied, the placeholder is removed automatically.** It is identified only by `Sid: RolustPlaceholder`. Principals that you add to this Statement by hand are removed along with it.
- **The placeholder does not appear in the warning about unmanaged principals.** It is Rolust's own Statement. On the diff review screen (screen 4), a note in the card shows when the apply removes or inserts the placeholder.

**If you want to start a managed role from an empty state**, put a Statement of the same form by hand (an example to pass to `aws iam create-role` is in "Reference: create a role with an empty trust policy" in [setup.md](setup.md)). An IAM role cannot be created without a trust policy. If you set the `Sid` to `RolustPlaceholder`, Rolust removes it when you add the first user.

## When you create managed roles with Terraform

Rolust rewrites the trust policy, so **do not let Terraform manage `assume_role_policy`**. If you leave it as it is, the next `terraform apply` rolls back what Rolust applied.

```hcl
resource "aws_iam_role" "managed" {
  name               = "Example"
  assume_role_policy = jsonencode({ /* the initial placeholder */ })

  # This tag decides that the role is managed. The name does not matter.
  tags = {
    "rolust:managed" = "true"
  }

  lifecycle {
    ignore_changes = [assume_role_policy]
  }
}
```

`infra/` creates only Rolust's own execution roles, so it does not contain this setting. You need it when you create managed roles with IaC.

## Registering a role — it is linked to the user pool as it is, and the IAM users in its trust policy are imported

**Registering = linking**: when you register a new IAM role, the role becomes the last column of Role assignments. There is no separate "link a role" operation. You change the order of the columns all at once with "Edit order" on the IAM roles screen and save it (nothing is written to AWS. Until you save, the original order stays).

**At registration**: after the tag check, Rolust reads the trust policy of the role (`iam:GetRole`, only for roles with the managed tag), and imports the IAM users in its `Effect: Allow` Statements as IAM users of the user pool and as applied assignments. They appear checked in the matrix. The success notification shows the number of users imported (and how many of them were newly registered).

- **What is imported**: IAM users of the form `arn:aws:iam::<12 digits>:user/<name>` (without a path). Users of other accounts are imported too. If the user is not yet registered in the user pool, an IAM user is created; if it is already registered, none is created. Allows with a `Condition` are imported too. If you uncheck that user and apply, the user is also removed from the conditional Statement. ARNs are compared case-sensitively, so users that differ only in case are registered as different users.
- **What is not imported**: IAM users with a path, roles, services, the account root, wildcards, principals of `Deny`, and deleted IAM users (they remain in the trust policy as a unique ID `AIDA…`). As before, these are flagged as unmanaged in the diff review.
- **When it cannot be read**: if even one trust policy cannot be read, registration is refused without changing anything (the AWS error code is shown). A role whose managed tag has been removed gets `AccessDenied`, so attach the tag again ("Tagging the target role"). Right after `terraform apply`, registration can be refused because IAM propagation is delayed. Nothing is written, so wait a little and register again.
- **Roles in an account other than the deployment account** are handled the same way: Rolust assumes the Reader on the target side, reads the trust policy, and imports ([cross-account.md](cross-account.md)). If the Reader cannot be assumed, registration is refused without changing anything (the AWS error code and how to fix it are shown).
- Registering **a role that is already registered** again returns 409 without changing anything (the import writes assignments as applied, so doing it for an already registered role would overwrite unapplied checks).
- **When it fails**: if registration fails partway, the role remains unregistered (it appears neither in the list nor in the matrix), and the IAM users already imported may remain. Doing the same registration again continues and fixes it (running it any number of times gives the same result). The role is committed last, so it never ends up "registered but not linked".

**Existing roles are not imported again.** The assignments of a registered role stay as the records made in the matrix. To realign the trust policy and the records, apply or discard the unapplied checks, unregister the role, and register it again (unapplied checks are removed when the role is unregistered). If you want to align only the drifted users with the current state of the trust policy without removing the assignments, you can also use "Make the records match IAM" ("Fixing trust policy drift" below).

## Fixing trust policy drift — "Make IAM match the records" and "Make the records match IAM"

For a role in which "Check trust policies" on the IAM roles screen found drift, you can fix it role by role from the "Details" modal, with one of the following 2 operations. The person who operates chooses which side is correct. In both, at the moment you press the button, Rolust reads the trust policy again and recalculates the drift (the check result on the screen is not used). Unmanaged principals and the placeholder are not touched.

| | Make IAM match the records (create request) | Make the records match IAM |
|---|---|---|
| What is treated as correct | Rolust's records (the applied assignments) | The current trust policy in IAM |
| When to use it | The trust policy was tampered with or changed by mistake from outside Rolust | The change from outside Rolust was legitimate (you want to align the records with reality) |
| What happens | A **draft request** with the drift as input is created, and you move to the diff review screen. AWS does not change until you instruct the apply | Only Rolust's records (the assignments) are updated. **The AWS trust policy is not rewritten** |
| Permission | Creating the request needs `editor` or above. Applying needs `applier` | `editor` or above |
| A role with an unapplied request (draft / failed) | Cannot be created (the reason and the request ID are shown. Apply or discard the request first) | Cannot be run (the same) |
| History | It appears in the request history as a request of "Drift repair (make IAM match the records)" | A request of "Records adopted (AWS was not modified)" (status Applied) appears in the request history, with the person who ran it |

- When you press "Make the records match IAM", the same details screen switches to a confirmation view (no separate modal opens), and you choose between "Cancel" and "Update records". The ARNs of the users to add to the records and to remove from the records are shown. **Unapplied edits for those users (changes to checks made in the matrix) are overwritten.** Only the cells of the drifted users are written; other cells do not change.
- If some records could not be updated during "Make the records match IAM", the users that failed are listed. Running it again recalculates the drift and fixes the rest.
- When "Make the records match IAM" succeeds for every user, the row of that role becomes "Recheck needed" (the check result is not updated automatically by the operation). Press "Check trust policies" again to confirm that it has become "Matches".
- Only the drift of users registered in the user pool is in scope. Unregistered users, users of accounts not in the allow list, and unmanaged principals are not counted as drift, and neither operation imports or removes them.

## Unregistering an IAM role — its assignments are removed, and the role and its trust policy in AWS do not change

You can unregister an IAM role only when it has no unapplied (draft / failed) request. If one remains, the confirmation that opens from "Unregister" in the list shows the reason and how to fix it, the API (`DELETE /roles?arn=<role ARN>`) also returns 409, and nothing is removed. Apply the unapplied request, or discard it in the request history. Being linked to the user pool is not a reason that prevents unregistering. If assignments (checked or applied, including unapplied changes) remain, the confirmation shows their number (and how many of them are unapplied changes), and "Unregister with its assignments" also removes all assignments of that role. The IAM users remain in the user pool.

Unregistering removes only Rolust's records (the role, the link, the assignments). **It does not touch the IAM role or its trust policy in AWS** (Rolust's execution roles do not have `iam:DeleteRole`). The unregistered role is no longer managed by Rolust (it appears neither as a column of the matrix nor in requests).

- **If you want to remove Rolust's IAM users from the trust policy**, uncheck them in Role assignments, request and apply the change, and only then unregister.
- The requests of that role remain in the request history. **You can register it again with the same ARN**, and then the requests from before it was unregistered are also shown as requests of that role (the request history shows roles by ARN).
- Unregistering removes things in the order "link → assignments → role". If it fails partway, the role remains registered (it does not appear as a column of the matrix). Unregistering again continues and cleans up.
