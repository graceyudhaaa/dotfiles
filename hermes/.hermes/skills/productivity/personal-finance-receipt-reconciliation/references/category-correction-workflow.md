# Receipt Category Correction Workflow

Use this when the user explicitly authorizes category/comment corrections in the ledger.

## Rules

- Update the source ledger and its categorization reference together.
- Search the full ledger for every matching sender, receiver, or merchant; do not edit only the first visible occurrence.
- Preserve date, amount, direction, sender, receiver, and message ID. Change only the authorized category and comment/subcategory.
- Update the reference category list, sender → receiver mapping, receiver index, category-pattern definitions, and counts.
- Verify the number of changed rows and read both notes back before reporting completion.

## Established mappings

- Housing → Rent: rent payments.
- Giving & Donations → Catholic Mass Offertory: Catholic Mass collections/offertory and religious or charitable donations.
- Food & Dining → Shared Meal Reimbursement: repayment to a friend for the user's share of food initially paid by the friend. Do not record the friend's original payment as the user's expense.
- Other: only unresolved or intentionally miscellaneous transactions; do not use it for known rent, offertory, or food reimbursements.

When applying a comment from one month to a matching transaction in another month, copy the semantic comment while keeping the other transaction fields unchanged.