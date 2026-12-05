# Star Schema – DIH Goons Games Sales Data Warehouse

![Star schema](images/star_schema.png)

**Grain:** one row in `FactSales` = one completed sales transaction line (one game, one storefront, one country/region, one date). A line can include several licenses (`quantity`).

```mermaid
erDiagram
    DimDate ||--o{ FactSales : "date_key"
    DimGame ||--o{ FactSales : "game_key"
    DimStorefront ||--o{ FactSales : "storefront_key"
    DimRegion ||--o{ FactSales : "region_key"

    FactSales {
        int sales_key PK
        varchar source_line_id UK "traceability"
        int date_key FK
        int game_key FK
        int storefront_key FK
        int region_key FK
        int quantity "measure"
        decimal unit_list_price
        decimal gross_sales "measure"
        decimal discount_amount "measure"
        decimal net_sales "measure"
    }
    DimDate {
        int date_key PK "YYYYMMDD"
        date full_date
        tinyint day_of_month
        tinyint month_num
        varchar month_name
        tinyint quarter_num
        smallint year_num
    }
    DimGame {
        int game_key PK "surrogate"
        varchar game_id UK "business key"
        varchar title
        varchar genre
        date release_date
    }
    DimStorefront {
        int storefront_key PK "surrogate"
        varchar storefront_id UK "business key"
        varchar name
        varchar platform_category
    }
    DimRegion {
        int region_key PK "surrogate"
        varchar country UK
        varchar region_group
    }
```

**Measures**
- `gross_sales = quantity × unit_list_price`
- `net_sales = gross_sales − discount_amount`

Net sales are before taxes, refunds and storefront fees. They are revenue, not profit.

**Relationships:** each dimension's primary key links to a foreign key in `FactSales` (one-to-many).

**Hierarchy used for roll-up and drill-down:** Year → Quarter → Month → Day (DimDate), and Region group → Country (DimRegion).
