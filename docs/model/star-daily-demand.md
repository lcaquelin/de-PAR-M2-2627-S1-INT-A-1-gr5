# Star schema: daily demand

The table the ML team asked for: units sold per product, per country, per day.
A sketch only; it is built and tested in lesson 5.

## 1. Business process

Selling products: a customer places an order, and each order line sells some
units of one product at a price.

## 2. Grain

**One row per product, per country, per day: `(p_id, country, order_date)`.**

## 3. Dimensions

| Dimension | Key | Attributes | Comes from |
|---|---|---|---|
| `dim_product` | `p_id` | name, current catalogue price (overwritten on change, no history), category name | `product`, `category` |
| `dim_date` | `order_date` | day, ISO week, month, quarter, year, weekday | generated; the forecast needs seasonality, so the week of the year matters |
| country | `country` | the country name itself | `shipping_details.country` |

Country is a single column with six values, so it stays a degenerate dimension
on the fact for now. It becomes `dim_country` only if we need attributes such
as a region or a VAT rate.

## 4. Facts

| Fact | Definition | Additive? |
|---|---|---|
| `units_sold` | `SUM(order_items.qty)` | Yes, across every dimension |
| `revenue_eur` | `SUM(order_items.qty * order_items.price_at_purchase)` | Yes, across every dimension |
| `order_lines` | `COUNT(*)` of order lines | Yes; useful to check the collapse ratio in lesson 4 |

An average price per unit would be **not** additive. It is computed as
`revenue_eur / units_sold` at query time, never stored and summed.

```mermaid
erDiagram
  FCT_DAILY_DEMAND }o--|| DIM_PRODUCT : "p_id"
  FCT_DAILY_DEMAND }o--|| DIM_DATE : "order_date"
  FCT_DAILY_DEMAND {
    string p_id FK
    string country
    date order_date FK
    int units_sold
    numeric revenue_eur
    int order_lines
  }
  DIM_PRODUCT {
    string p_id PK
    string p_name
    numeric price
    string category_name
  }
  DIM_DATE {
    date order_date PK
    int day_of_month
    int iso_week
    int month
    int quarter
    int year
    string weekday
  } 
```

## What this sketch tells the platform to carry

These columns must survive from the first ingestion (lesson 3) to gold. If any
of them is dropped upstream, the table cannot be built.

- `orders`: `order_id`, `buyer_id`, `order_date`
- `order_items`: `order_id`, `p_id`, `qty`, `price_at_purchase`
- `customer_shipping`: `c_id`, `address_id`, `is_default`
- `shipping_details`: `address_id`, `country`
- `product`: `p_id`, `p_name`, `price`, `category_id`
- `category`: `category_id`, `name`

## Traps found while sketching

- **The order does not record where it shipped.** Country comes from the
  buyer's addresses, and a customer has 1 to 3 of them (33,219 have one, 33,561
  two, 33,220 three). Joining on all of them would count each sale up to three
  times. The rule that picks one row exists in the data: every one of the
  100,000 buyers has exactly one address with `is_default = 1`, and no order's
  buyer lacks one (checked on the export, 2026-10-29). The limit: this is the
  buyer's *current* default address, not the address at the time of the order.
- **Duplicates must go first.** The order history contains orders loaded more
  than once. If silver does not remove them, those sales are counted more than
  once in `units_sold`. The rule is decided in lesson 5, and this table
  inherits it.
- **The seller is not a dimension here.** An order line records the product,
  not which seller sold it, and a product can have several sellers
  (`seller_products`). At this grain the seller is unknown.
