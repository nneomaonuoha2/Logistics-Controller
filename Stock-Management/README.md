# Supply Chain Inventory Tracker Smart Contract

## Overview

A decentralized inventory management system built on the Stacks blockchain for real-time product tracking across supply chains. This smart contract enables businesses to monitor stock levels, manage vendor relationships, track reorder points, and maintain comprehensive transaction histories with multi-user access controls and audit trails.

## Features

- **Product Catalog Management**: Register and update product information with detailed attributes
- **Vendor Directory**: Maintain supplier relationships and contact information
- **Inventory Tracking**: Real-time stock level monitoring with increase/decrease operations
- **Reorder Management**: Automatic threshold monitoring for low-stock alerts
- **Transaction History**: Immutable audit log of all inventory movements
- **Access Control**: Role-based permissions with administrator and manager levels
- **Batch Operations**: Efficient bulk updates for reorder thresholds
- **Emergency Adjustments**: Administrator-only stock corrections
- **Inventory Transfers**: Move stock between different products

## Contract Constants

### Error Codes

**Authorization Errors**
- `ERR-UNAUTHORIZED-ACCESS (u100)`: User lacks required permissions
- `ERR-INVALID-PRINCIPAL-ADDRESS (u111)`: Invalid or burn address provided

**Resource Errors**
- `ERR-RESOURCE-NOT-FOUND (u101)`: Product does not exist
- `ERR-DUPLICATE-ITEM-EXISTS (u104)`: Product already registered
- `ERR-SUPPLIER-DOES-NOT-EXIST (u105)`: Vendor not found

**Inventory Errors**
- `ERR-INSUFFICIENT-INVENTORY (u102)`: Not enough stock for operation
- `ERR-IDENTICAL-ITEM-TRANSFER (u110)`: Cannot transfer to same product

**Validation Errors**
- `ERR-INVALID-QUANTITY-VALUE (u103)`: Invalid quantity provided
- `ERR-INVALID-PRICE-VALUE (u106)`: Invalid price value
- `ERR-INVALID-THRESHOLD-VALUE (u107)`: Invalid threshold value
- `ERR-INVALID-NAME-FORMAT (u108)`: Name format validation failed
- `ERR-INVALID-DESCRIPTION-FORMAT (u109)`: Description format validation failed

## Data Structures

### Product Catalog
```clarity
{
    name: (string-ascii 50),
    description: (string-ascii 200),
    quantity-in-stock: uint,
    reorder-threshold: uint,
    unit-price: uint,
    supplier-id: uint,
    created-at-block: uint,
    updated-at-block: uint
}
```

### Vendor Directory
```clarity
{
    company-name: (string-ascii 100),
    contact-info: (string-ascii 100),
    is-active: bool,
    registered-at-block: uint
}
```

### Transaction History
```clarity
{
    item-id: uint,
    transaction-type: (string-ascii 10),
    quantity: uint,
    executed-at-block: uint,
    executed-by: principal
}
```

## Public Functions

### Access Management

**grant-manager-access**
```clarity
(grant-manager-access (user-principal principal))
```
Grants inventory management permissions to a user. Administrator only.

**revoke-manager-access**
```clarity
(revoke-manager-access (user-principal principal))
```
Revokes inventory management permissions from a user. Administrator only.

### Vendor Management

**register-new-vendor**
```clarity
(register-new-vendor (company-name (string-ascii 100)) (contact-information (string-ascii 100)))
```
Registers a new supplier in the system. Returns the new supplier ID.

**modify-vendor-details**
```clarity
(modify-vendor-details (supplier-identifier uint) (company-name (string-ascii 100)) 
                       (contact-information (string-ascii 100)) (active-status bool))
```
Updates existing vendor information and status.

### Product Management

**register-inventory-product**
```clarity
(register-inventory-product (product-name (string-ascii 50)) 
                           (product-description (string-ascii 200)) 
                           (starting-quantity uint) 
                           (minimum-threshold uint) 
                           (cost-per-unit uint) 
                           (supplier-identifier uint))
```
Registers a new product in the inventory catalog. Returns the new product ID.

**modify-product-details**
```clarity
(modify-product-details (product-identifier uint) 
                       (product-name (string-ascii 50)) 
                       (product-description (string-ascii 200)) 
                       (minimum-threshold uint) 
                       (cost-per-unit uint))
```
Updates product information without affecting inventory quantity.

### Inventory Operations

**increase-product-quantity**
```clarity
(increase-product-quantity (product-identifier uint) (quantity-to-add uint))
```
Increases inventory stock through restocking operations.

**decrease-product-quantity**
```clarity
(decrease-product-quantity (product-identifier uint) (quantity-to-remove uint))
```
Decreases inventory stock through sales or usage.

**relocate-inventory-between-products**
```clarity
(relocate-inventory-between-products (source-product-id uint) 
                                     (destination-product-id uint) 
                                     (quantity-to-transfer uint))
```
Transfers inventory quantity from one product to another.

**force-set-quantity**
```clarity
(force-set-quantity (product-identifier uint) (new-quantity uint))
```
Emergency function to directly override stock quantity. Administrator only.

### Batch Operations

**update-multiple-reorder-points**
```clarity
(update-multiple-reorder-points (threshold-updates (list 10 { item-id: uint, reorder-threshold: uint })))
```
Processes multiple reorder threshold updates in a single operation. Maximum 10 updates per call.

## Read-Only Functions

**retrieve-vendor-information**
```clarity
(retrieve-vendor-information (supplier-identifier uint))
```
Returns complete vendor information.

**retrieve-product-information**
```clarity
(retrieve-product-information (product-identifier uint))
```
Returns complete product information.

**retrieve-transaction-details**
```clarity
(retrieve-transaction-details (transaction-identifier uint))
```
Returns transaction record details.

**check-reorder-status**
```clarity
(check-reorder-status (product-identifier uint))
```
Returns true if product inventory is below reorder threshold.

**query-current-stock-quantity**
```clarity
(query-current-stock-quantity (product-identifier uint))
```
Returns current stock quantity for a product.

**calculate-inventory-value**
```clarity
(calculate-inventory-value (product-identifier uint))
```
Calculates total monetary value of inventory for a product.

**get-next-item-id**
```clarity
(get-next-item-id)
```
Returns the next available product identifier.

**get-next-supplier-id**
```clarity
(get-next-supplier-id)
```
Returns the next available supplier identifier.

**get-next-transaction-id**
```clarity
(get-next-transaction-id)
```
Returns the next available transaction identifier.

**is-user-authorized**
```clarity
(is-user-authorized (user-principal principal))
```
Verifies if a user has inventory management authorization.

## Validation Rules

### Text Fields
- Product names: 1-50 characters
- Product descriptions: 1-200 characters
- Vendor names: 1-100 characters
- Contact information: 1-100 characters

### Numeric Fields
- Quantities: Must be non-negative (>= 0)
- Prices: Must be positive (> 0)
- Thresholds: Must be non-negative (>= 0)

### Principals
- Cannot be the burn address: `SP000000000000000000002Q6VF78`

## Transaction Types

The contract records three types of inventory transactions:
- `"in"`: Inventory increase (restocking, transfers in)
- `"out"`: Inventory decrease (sales, transfers out)
- `"adjust"`: Emergency adjustments by administrator

## Access Control Hierarchy

1. **Contract Administrator**: Full system privileges, set at deployment
   - Grant/revoke manager access
   - Emergency stock adjustments
   - All manager capabilities

2. **Inventory Managers**: Operational privileges
   - Register and update products
   - Register and update vendors
   - Perform inventory operations
   - Batch threshold updates

3. **Public**: Read-only access
   - Query product information
   - Query vendor information
   - Check reorder status
   - View transaction history

## Usage Examples

### Register a Vendor
```clarity
(contract-call? .inventory-tracker register-new-vendor 
    "Acme Supplies Inc" 
    "contact@acmesupplies.com")
```

### Register a Product
```clarity
(contract-call? .inventory-tracker register-inventory-product 
    "Widget A" 
    "Standard widget for industrial use" 
    u100 
    u20 
    u50 
    u1)
```

### Restock Inventory
```clarity
(contract-call? .inventory-tracker increase-product-quantity u1 u50)
```

### Process Sale
```clarity
(contract-call? .inventory-tracker decrease-product-quantity u1 u10)
```

### Check if Reorder Needed
```clarity
(contract-call? .inventory-tracker check-reorder-status u1)
```