;; Supply Chain Inventory Tracker Smart Contract
;; A decentralized inventory management system for real-time product tracking across supply chains.
;; Enables businesses to monitor stock levels, manage vendor relationships, track reorder points,
;; and maintain comprehensive transaction histories with multi-user access controls and audit trails.
;; Supports batch operations for efficiency and emergency adjustments for inventory corrections.

;; Contract administrator with full system privileges
(define-constant contract-administrator tx-sender)

;; Authorization and access control error codes
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-INVALID-PRINCIPAL-ADDRESS (err u111))

;; Resource lookup error codes
(define-constant ERR-RESOURCE-NOT-FOUND (err u101))
(define-constant ERR-DUPLICATE-ITEM-EXISTS (err u104))
(define-constant ERR-SUPPLIER-DOES-NOT-EXIST (err u105))

;; Inventory operation error codes
(define-constant ERR-INSUFFICIENT-INVENTORY (err u102))
(define-constant ERR-IDENTICAL-ITEM-TRANSFER (err u110))

;; Input validation error codes
(define-constant ERR-INVALID-QUANTITY-VALUE (err u103))
(define-constant ERR-INVALID-PRICE-VALUE (err u106))
(define-constant ERR-INVALID-THRESHOLD-VALUE (err u107))
(define-constant ERR-INVALID-NAME-FORMAT (err u108))
(define-constant ERR-INVALID-DESCRIPTION-FORMAT (err u109))

;; Sequence generator for unique product identifiers
(define-data-var next-inventory-item-identifier uint u1)

;; Sequence generator for unique vendor identifiers
(define-data-var next-supplier-identifier uint u1)

;; Sequence generator for unique transaction log identifiers
(define-data-var next-transaction-log-identifier uint u1)

;; Primary data store for all inventory products and their attributes
(define-map product-catalog
    { item-id: uint }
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
)

;; Primary data store for vendor information and status
(define-map vendor-directory
    { supplier-id: uint }
    {
        company-name: (string-ascii 100),
        contact-info: (string-ascii 100),
        is-active: bool,
        registered-at-block: uint
    }
)

;; Immutable audit log for all inventory movements and changes
(define-map transaction-history-log
    { transaction-id: uint }
    {
        item-id: uint,
        transaction-type: (string-ascii 10),
        quantity: uint,
        executed-at-block: uint,
        executed-by: principal
    }
)

;; Registry of users with inventory modification privileges
(define-map inventory-manager-registry principal bool)

;; Validates whether the caller has authorization to modify inventory data
(define-private (verify-user-authorization (user-principal principal))
    (or 
        (is-eq user-principal contract-administrator)
        (default-to false (map-get? inventory-manager-registry user-principal))
    )
)

;; Ensures principal address is legitimate and not a burn address
(define-private (validate-principal-address (user-principal principal))
    (not (is-eq user-principal 'SP000000000000000000002Q6VF78))
)

;; Validates that text content falls within specified length boundaries
(define-private (validate-text-boundaries (text-content (string-ascii 200)) (minimum-length uint) (maximum-length uint))
    (and (>= (len text-content) minimum-length) (<= (len text-content) maximum-length))
)

;; Validates vendor company name adheres to format requirements
(define-private (validate-vendor-name (company-name (string-ascii 100)))
    (validate-text-boundaries company-name u1 u100)
)

;; Validates vendor contact information meets format standards
(define-private (validate-contact-details (contact-information (string-ascii 100)))
    (validate-text-boundaries contact-information u1 u100)
)

;; Validates product name conforms to acceptable format
(define-private (validate-item-name (product-name (string-ascii 50)))
    (validate-text-boundaries product-name u1 u50)
)

;; Validates product description meets length requirements
(define-private (validate-item-description (product-description (string-ascii 200)))
    (validate-text-boundaries product-description u1 u200)
)

;; Confirms numeric value is strictly positive
(define-private (validate-positive-value (numeric-value uint))
    (> numeric-value u0)
)

;; Confirms numeric value is zero or positive
(define-private (validate-non-negative-value (numeric-value uint))
    (>= numeric-value u0)
)

;; Confirms vendor record exists and is valid in the system
(define-private (confirm-vendor-exists (supplier-identifier uint))
    (and 
        (> supplier-identifier u0)
        (< supplier-identifier (var-get next-supplier-identifier))
        (is-some (map-get? vendor-directory { supplier-id: supplier-identifier }))
    )
)

;; Confirms product record exists and is valid in the catalog
(define-private (confirm-product-exists (product-identifier uint))
    (and 
        (> product-identifier u0)
        (< product-identifier (var-get next-inventory-item-identifier))
        (is-some (map-get? product-catalog { item-id: product-identifier }))
    )
)

;; Grants inventory management permissions to a designated user
(define-public (grant-manager-access (user-principal principal))
    (begin
        (asserts! (is-eq tx-sender contract-administrator) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (validate-principal-address user-principal) ERR-INVALID-PRINCIPAL-ADDRESS)
        (ok (map-set inventory-manager-registry user-principal true))
    )
)

;; Revokes inventory management permissions from a user
(define-public (revoke-manager-access (user-principal principal))
    (begin
        (asserts! (is-eq tx-sender contract-administrator) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (validate-principal-address user-principal) ERR-INVALID-PRINCIPAL-ADDRESS)
        (ok (map-delete inventory-manager-registry user-principal))
    )
)

;; Registers a new supplier vendor in the system directory
(define-public (register-new-vendor (company-name (string-ascii 100)) (contact-information (string-ascii 100)))
    (let ((new-supplier-id (var-get next-supplier-identifier)))
        (asserts! (verify-user-authorization tx-sender) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (validate-vendor-name company-name) ERR-INVALID-NAME-FORMAT)
        (asserts! (validate-contact-details contact-information) ERR-INVALID-NAME-FORMAT)
        (map-set vendor-directory 
            { supplier-id: new-supplier-id }
            {
                company-name: company-name,
                contact-info: contact-information,
                is-active: true,
                registered-at-block: block-height
            }
        )
        (var-set next-supplier-identifier (+ new-supplier-id u1))
        (ok new-supplier-id)
    )
)

;; Modifies existing vendor details and status
(define-public (modify-vendor-details (supplier-identifier uint) (company-name (string-ascii 100)) (contact-information (string-ascii 100)) (active-status bool))
    (let ((current-vendor-record (map-get? vendor-directory { supplier-id: supplier-identifier })))
        (asserts! (verify-user-authorization tx-sender) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (confirm-vendor-exists supplier-identifier) ERR-SUPPLIER-DOES-NOT-EXIST)
        (asserts! (validate-vendor-name company-name) ERR-INVALID-NAME-FORMAT)
        (asserts! (validate-contact-details contact-information) ERR-INVALID-NAME-FORMAT)
        (map-set vendor-directory 
            { supplier-id: supplier-identifier }
            {
                company-name: company-name,
                contact-info: contact-information,
                is-active: active-status,
                registered-at-block: (get registered-at-block (unwrap-panic current-vendor-record))
            }
        )
        (ok true)
    )
)

;; Retrieves complete vendor information by identifier
(define-read-only (retrieve-vendor-information (supplier-identifier uint))
    (map-get? vendor-directory { supplier-id: supplier-identifier })
)

;; Registers a new product in the inventory catalog
(define-public (register-inventory-product 
    (product-name (string-ascii 50)) 
    (product-description (string-ascii 200)) 
    (starting-quantity uint) 
    (minimum-threshold uint) 
    (cost-per-unit uint) 
    (supplier-identifier uint)
)
    (let ((new-product-id (var-get next-inventory-item-identifier)))
        (asserts! (verify-user-authorization tx-sender) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (validate-item-name product-name) ERR-INVALID-NAME-FORMAT)
        (asserts! (validate-item-description product-description) ERR-INVALID-DESCRIPTION-FORMAT)
        (asserts! (validate-non-negative-value starting-quantity) ERR-INVALID-QUANTITY-VALUE)
        (asserts! (validate-non-negative-value minimum-threshold) ERR-INVALID-THRESHOLD-VALUE)
        (asserts! (validate-positive-value cost-per-unit) ERR-INVALID-PRICE-VALUE)
        (asserts! (confirm-vendor-exists supplier-identifier) ERR-SUPPLIER-DOES-NOT-EXIST)
        
        (map-set product-catalog 
            { item-id: new-product-id }
            {
                name: product-name,
                description: product-description,
                quantity-in-stock: starting-quantity,
                reorder-threshold: minimum-threshold,
                unit-price: cost-per-unit,
                supplier-id: supplier-identifier,
                created-at-block: block-height,
                updated-at-block: block-height
            }
        )
        
        (if (> starting-quantity u0)
            (record-inventory-transaction new-product-id "in" starting-quantity)
            true
        )
        
        (var-set next-inventory-item-identifier (+ new-product-id u1))
        (ok new-product-id)
    )
)

;; Modifies product attributes without affecting inventory quantity
(define-public (modify-product-details 
    (product-identifier uint) 
    (product-name (string-ascii 50)) 
    (product-description (string-ascii 200)) 
    (minimum-threshold uint) 
    (cost-per-unit uint)
)
    (let ((current-product-record (map-get? product-catalog { item-id: product-identifier })))
        (asserts! (verify-user-authorization tx-sender) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (confirm-product-exists product-identifier) ERR-RESOURCE-NOT-FOUND)
        (asserts! (validate-item-name product-name) ERR-INVALID-NAME-FORMAT)
        (asserts! (validate-item-description product-description) ERR-INVALID-DESCRIPTION-FORMAT)
        (asserts! (validate-non-negative-value minimum-threshold) ERR-INVALID-THRESHOLD-VALUE)
        (asserts! (validate-positive-value cost-per-unit) ERR-INVALID-PRICE-VALUE)
        
        (let ((product-data (unwrap-panic current-product-record)))
            (map-set product-catalog 
                { item-id: product-identifier }
                {
                    name: product-name,
                    description: product-description,
                    quantity-in-stock: (get quantity-in-stock product-data),
                    reorder-threshold: minimum-threshold,
                    unit-price: cost-per-unit,
                    supplier-id: (get supplier-id product-data),
                    created-at-block: (get created-at-block product-data),
                    updated-at-block: block-height
                }
            )
        )
        (ok true)
    )
)

;; Retrieves complete product information by identifier
(define-read-only (retrieve-product-information (product-identifier uint))
    (map-get? product-catalog { item-id: product-identifier })
)

;; Increases inventory quantity for a product through restocking
(define-public (increase-product-quantity (product-identifier uint) (quantity-to-add uint))
    (let ((current-product-record (map-get? product-catalog { item-id: product-identifier })))
        (asserts! (verify-user-authorization tx-sender) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (confirm-product-exists product-identifier) ERR-RESOURCE-NOT-FOUND)
        (asserts! (validate-positive-value quantity-to-add) ERR-INVALID-QUANTITY-VALUE)
        
        (let ((product-data (unwrap-panic current-product-record)))
            (map-set product-catalog 
                { item-id: product-identifier }
                (merge product-data {
                    quantity-in-stock: (+ (get quantity-in-stock product-data) quantity-to-add),
                    updated-at-block: block-height
                })
            )
            (record-inventory-transaction product-identifier "in" quantity-to-add)
        )
        (ok true)
    )
)

;; Decreases inventory quantity for a product through sales or usage
(define-public (decrease-product-quantity (product-identifier uint) (quantity-to-remove uint))
    (let ((current-product-record (map-get? product-catalog { item-id: product-identifier })))
        (asserts! (verify-user-authorization tx-sender) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (confirm-product-exists product-identifier) ERR-RESOURCE-NOT-FOUND)
        (asserts! (validate-positive-value quantity-to-remove) ERR-INVALID-QUANTITY-VALUE)
        
        (let ((product-data (unwrap-panic current-product-record)))
            (asserts! (>= (get quantity-in-stock product-data) quantity-to-remove) ERR-INSUFFICIENT-INVENTORY)
            (map-set product-catalog 
                { item-id: product-identifier }
                (merge product-data {
                    quantity-in-stock: (- (get quantity-in-stock product-data) quantity-to-remove),
                    updated-at-block: block-height
                })
            )
            (record-inventory-transaction product-identifier "out" quantity-to-remove)
        )
        (ok true)
    )
)

;; Transfers inventory quantity from one product to another product
(define-public (relocate-inventory-between-products (source-product-id uint) (destination-product-id uint) (quantity-to-transfer uint))
    (let (
        (source-product-record (map-get? product-catalog { item-id: source-product-id }))
        (destination-product-record (map-get? product-catalog { item-id: destination-product-id }))
    )
        (asserts! (verify-user-authorization tx-sender) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (confirm-product-exists source-product-id) ERR-RESOURCE-NOT-FOUND)
        (asserts! (confirm-product-exists destination-product-id) ERR-RESOURCE-NOT-FOUND)
        (asserts! (validate-positive-value quantity-to-transfer) ERR-INVALID-QUANTITY-VALUE)
        (asserts! (not (is-eq source-product-id destination-product-id)) ERR-IDENTICAL-ITEM-TRANSFER)
        
        (let (
            (source-data (unwrap-panic source-product-record))
            (destination-data (unwrap-panic destination-product-record))
        )
            (asserts! (>= (get quantity-in-stock source-data) quantity-to-transfer) ERR-INSUFFICIENT-INVENTORY)
            
            (map-set product-catalog 
                { item-id: source-product-id }
                (merge source-data {
                    quantity-in-stock: (- (get quantity-in-stock source-data) quantity-to-transfer),
                    updated-at-block: block-height
                })
            )
            
            (map-set product-catalog 
                { item-id: destination-product-id }
                (merge destination-data {
                    quantity-in-stock: (+ (get quantity-in-stock destination-data) quantity-to-transfer),
                    updated-at-block: block-height
                })
            )
            
            (record-inventory-transaction source-product-id "out" quantity-to-transfer)
            (record-inventory-transaction destination-product-id "in" quantity-to-transfer)
        )
        (ok true)
    )
)

;; Creates an immutable record of inventory transaction in the audit log
(define-private (record-inventory-transaction (product-identifier uint) (transaction-type (string-ascii 10)) (quantity-affected uint))
    (let ((new-transaction-id (var-get next-transaction-log-identifier)))
        (map-set transaction-history-log
            { transaction-id: new-transaction-id }
            {
                item-id: product-identifier,
                transaction-type: transaction-type,
                quantity: quantity-affected,
                executed-at-block: block-height,
                executed-by: tx-sender
            }
        )
        (var-set next-transaction-log-identifier (+ new-transaction-id u1))
        true
    )
)

;; Retrieves transaction record details by identifier
(define-read-only (retrieve-transaction-details (transaction-identifier uint))
    (map-get? transaction-history-log { transaction-id: transaction-identifier })
)

;; Determines if product inventory has fallen below reorder threshold
(define-read-only (check-reorder-status (product-identifier uint))
    (match (map-get? product-catalog { item-id: product-identifier })
        product-data (< (get quantity-in-stock product-data) (get reorder-threshold product-data))
        false
    )
)

;; Queries the current stock quantity for a specific product
(define-read-only (query-current-stock-quantity (product-identifier uint))
    (match (map-get? product-catalog { item-id: product-identifier })
        product-data (some (get quantity-in-stock product-data))
        none
    )
)

;; Calculates total monetary value of inventory for a product
(define-read-only (calculate-inventory-value (product-identifier uint))
    (match (map-get? product-catalog { item-id: product-identifier })
        product-data (some (* (get quantity-in-stock product-data) (get unit-price product-data)))
        none
    )
)

;; Returns the next available product identifier for new items
(define-read-only (get-next-item-id)
    (var-get next-inventory-item-identifier)
)

;; Returns the next available supplier identifier for new vendors
(define-read-only (get-next-supplier-id)
    (var-get next-supplier-identifier)
)

;; Returns the next available transaction identifier for new logs
(define-read-only (get-next-transaction-id)
    (var-get next-transaction-log-identifier)
)

;; Verifies if a user has inventory management authorization
(define-read-only (is-user-authorized (user-principal principal))
    (verify-user-authorization user-principal)
)

;; Processes multiple reorder threshold updates in a single operation
(define-public (update-multiple-reorder-points (threshold-updates (list 10 { item-id: uint, reorder-threshold: uint })))
    (begin
        (asserts! (verify-user-authorization tx-sender) ERR-UNAUTHORIZED-ACCESS)
        (ok (map process-single-threshold-update threshold-updates))
    )
)

;; Applies a single threshold modification from batch update operation
(define-private (process-single-threshold-update (threshold-update { item-id: uint, reorder-threshold: uint }))
    (let ((product-identifier (get item-id threshold-update))
          (new-threshold (get reorder-threshold threshold-update))
          (current-product-record (map-get? product-catalog { item-id: product-identifier })))
        (if (and (confirm-product-exists product-identifier) (validate-non-negative-value new-threshold) (is-some current-product-record))
            (let ((product-data (unwrap-panic current-product-record)))
                (map-set product-catalog 
                    { item-id: product-identifier }
                    (merge product-data {
                        reorder-threshold: new-threshold,
                        updated-at-block: block-height
                    })
                )
                true
            )
            false
        )
    )
)

;; Emergency function to directly override stock quantity for corrections
(define-public (force-set-quantity (product-identifier uint) (new-quantity uint))
    (let ((current-product-record (map-get? product-catalog { item-id: product-identifier })))
        (asserts! (is-eq tx-sender contract-administrator) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (confirm-product-exists product-identifier) ERR-RESOURCE-NOT-FOUND)
        (asserts! (validate-non-negative-value new-quantity) ERR-INVALID-QUANTITY-VALUE)
        
        (let ((product-data (unwrap-panic current-product-record)))
            (map-set product-catalog 
                { item-id: product-identifier }
                (merge product-data {
                    quantity-in-stock: new-quantity,
                    updated-at-block: block-height
                })
            )
            (record-inventory-transaction product-identifier "adjust" new-quantity)
        )
        (ok true)
    )
)