# Data Governance and Access Policy

## 1. Data Classification Policy

Every column landed in the warehouse is classified below. Classification classes used:
- `public`: Non-sensitive data, public product details, or calendar dimensions.
- `internal`: Operational data for business metrics. No direct personal identification.
- `pii.contact`: Directly or indirectly identifies a living individual (contact/address information).
- `unclassified`: Free-text columns that cannot be proven clean deterministically and could contain unverified personal data.

### Classification Table

| Table | Column | Class | Owner | Why |
|---|---|---|---|---|
| `orders` | `order_id` | internal | the group | Primary operational identifier |
| `orders` | `customer_id` | pii.contact | the group | Foreign key indirectly identifying an individual |
| `orders` | `order_date` | internal | the group | Operational timestamp; no personal content |
| `orders` | `order_status` | internal | the group | Business state flag |
| `order_items` | `order_id` | internal | the group | Join key to orders |
| `order_items` | `product_id` | internal | the group | Catalog reference |
| `order_items` | `quantity` | internal | the group | Metric value |
| `order_items` | `unit_price` | internal | the group | Operational currency value |
| `products` | `product_id` | internal | the group | Catalog identifier |
| `products` | `product_name` | public | the group | Public product catalog metadata |
| `products` | `category` | public | the group | Public categorization |
| `customer_shipping` | `customer_id` | pii.contact | the group | Direct customer identity link |
| `customer_shipping` | `shipping_address_id` | internal | the group | Surrogate address foreign key |
| `shipping_details` | `shipping_address_id` | internal | the group | Surrogate address key |
| `shipping_details` | `shipping_address` | pii.contact | the group | Physical home/delivery location |
| `shipping_details` | `shipping_city` | internal | the group | City-level aggregate location |
| `shipping_details` | `shipping_country` | internal | the group | Country-level aggregate location |
| `shipping_details` | `phone` | pii.contact | the group | Direct telephone contact identifier |
| `reviews` | `review_id` | internal | the group | Primary review key |
| `reviews` | `product_id` | internal | the group | Catalog reference |
| `reviews` | `rating` | internal | the group | Numerical score (1 to 5) |
| `reviews` | `r_desc` | unclassified | the group | User free-text; may contain names, addresses, or phone numbers entered by users |
| `clickstream` | `event_id` | internal | the group | Telemetry event ID |
| `clickstream` | `session_id` | internal | the group | Anonymous browsing session identifier |
| `clickstream` | `buyer_id` | pii.contact | the group | User identifier linking click actions to a person |
| `clickstream` | `event_time` | internal | the group | Telemetry timestamp |

> **Requirement Note on Free-Text:** `reviews.r_desc` is deliberately designated as `unclassified`. Free-text comments cannot be guaranteed clean of personal telephone numbers, personal emails, or complaints containing names without content scrubbing. Treating it as unclassified prevents silent data leakage.

---

## 2. Access Matrix

| Role | public | internal | pii.contact | unclassified |
|---|---|---|---|---|
| **Analyst** | read | read | no | no |
| **Engineer** | read | read | read | read |
| **ML Service Account** | read | read | no | no |

### Exception and Request Procedure
When a role with a `no` grant genuinely requires restricted data (e.g., an Analyst auditing regional return anomalies needing address-level contact data, or an ML engineer training sentiment on reviews):
1. **Request Submission:** The requester files an access ticket stating:
   - Specific columns required.
   - Justification and business goal.
   - Target environment and required timeframe.
2. **Review:** The data owner ("the group") reviews the request.
3. **Fulfillment (Least Privilege):**
   - **First priority:** Build a sanitized/masked dbt view (e.g., tokenized customer IDs or anonymized review sentiments) rather than exposing raw PII.
   - **Temporary elevation:** If raw access is strictly required, temporary membership is granted to the Data Catalog Policy Tag reader group for a designated duration. Direct bucket or raw staging table permissions are never granted to analysts or automated ML service accounts.

---

## 3. Hardening and Known Gaps

### What is Enforced
- Data Catalog Policy Tags (`pii.contact`) are declared and bound to sensitive columns (`shipping_details.phone`, `shipping_details.shipping_address`).
- Unauthorized queries attempting `SELECT phone FROM shipping_details` fail with:
  `Access Denied: BigQuery BigQuery: User does not have fine-grained reader permissions to access column.`

### Lab Project Gaps (Honest Audit)
- In this shared university GCP lab project, students and services share broad project viewer/editor roles. True IAM separation between an Analyst persona and an Engineer persona is enforced through Data Catalog Taxonomy fine-grained access rather than strict project-level IAM boundaries.
- Airbyte raw staging tables retain raw landing schemas; access restrictions are concentrated on downstream BigQuery native tables and gold marts.