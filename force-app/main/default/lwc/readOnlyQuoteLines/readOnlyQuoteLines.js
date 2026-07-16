import { LightningElement, api, track, wire } from 'lwc';
import { CurrentPageReference } from 'lightning/navigation';  // Add this import
import { refreshApex } from '@salesforce/apex';
import { notifyRecordUpdateAvailable } from 'lightning/uiRecordApi';
import { NavigationMixin } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getQuoteLineItems from '@salesforce/apex/readOnlyQuoteLineItems.getReadOnlyQuoteLineItems';
import updateQuoteLineItem from '@salesforce/apex/OpportunityProductsRelatedListController.updateQuoteLineItem';
import deleteQuoteLineItem from '@salesforce/apex/OpportunityProductsRelatedListController.deleteQuoteLineItem';
import getBundleConfiguration from '@salesforce/apex/OpportunityProductsRelatedListController.getBundleConfiguration';
import saveBundleConfiguration from '@salesforce/apex/OpportunityProductsRelatedListController.saveBundleConfiguration';
import addChildToBundle from '@salesforce/apex/OpportunityProductsRelatedListController.addChildToBundle';

const MAX_DISPLAY_ROWS = 3;

const ACTIONS = [
    { label: 'Edit', name: 'edit' },
    { label: 'Delete', name: 'delete' },
    { label: 'Configure', name: 'configure' }
];

const COLUMNS = [
    {
        label: 'Product',
        fieldName: 'ProductLink',
        type: 'url',
        typeAttributes: {
            label: { fieldName: 'ProductName' },
            target: '_self'
        },
        sortable: true
    },
    { label: 'Product Description', fieldName: 'ProductDescription', type: 'text', sortable: true },
    { label: 'Sales Price', fieldName: 'UnitPrice', type: 'currency', typeAttributes: { currencyCode: { fieldName: 'CurrencyIsoCode' }, currencyDisplayAs: 'code' }, sortable: true },
    { label: 'Quantity', fieldName: 'Quantity', type: 'number', sortable: true },
    { label: 'Subtotal', fieldName: 'Subtotal', type: 'currency', typeAttributes: { currencyCode: { fieldName: 'CurrencyIsoCode' }, currencyDisplayAs: 'code' }, sortable: true },
    { label: 'Discount (%)', fieldName: 'DiscountDisplay', type: 'text', sortable: true },
    { label: 'Discount Amount', fieldName: 'DiscountAmount', type: 'currency', typeAttributes: { currencyCode: { fieldName: 'CurrencyIsoCode' }, currencyDisplayAs: 'code' }, sortable: true },
    { label: 'Total Price', fieldName: 'TotalPrice', type: 'currency', typeAttributes: { currencyCode: { fieldName: 'CurrencyIsoCode' }, currencyDisplayAs: 'code' }, sortable: true },
    { label: 'List Price', fieldName: 'ListPrice', type: 'currency', typeAttributes: { currencyCode: { fieldName: 'CurrencyIsoCode' }, currencyDisplayAs: 'code' }, sortable: true },
    {
        type: 'action',
        typeAttributes: { rowActions: ACTIONS }
    }
];
export default class ReadOnlyQuoteLines extends NavigationMixin(LightningElement) {
        @api recordId;
    
        @track isLoading = true;
        @track lineItems = [];
        @track allFlatItems = [];
        @track displayedItems = [];
        @track totalRecords = 0;
        @track syncedQuoteId;
        @track errorMessage;
        @track hasData = false;
        @track isEditable = true;
    
        columns = COLUMNS;
    
        // Edit Modal State
        @track isEditModalOpen = false;
        @track editedItem = {};
        @track isSaving = false;
        @track isFormInvalid = false;
    
        // View All Modal State
        @track isViewAllModalOpen = false;
    
        // Add Product State
        @track triggerAddProduct = false;
        @track showFlow = false;
        @track selectedLineItemId = null;
    
        // Configure Modal State
        @track isConfigureModalOpen = false;
        @track configureParent = {};
        @track bundleOptions = []; // Combined existing and potential, with {key: unique, isExisting: bool, Id (if existing), Product2Id, ProductName, ProductDescription, ListPrice, CurrencyIsoCode, Quantity, selected: bool}
        @track configureLoading = false;
        @track isConfigureSaving = false;
    
        get showAddProductAction() {
            return !!this.syncedQuoteId && this.isEditable;
        }
    
        get isLocked() {
            return !this.isEditable;
        }
    
        get columnsWithActions() {
            if (this.isLocked) {
                return this.columns.filter(col => col.type !== 'action');
            }
            return this.columns;
        }
    
        get hasBundleOptions() {
            return this.bundleOptions.length > 0;
        }
    
    
        // Wire Service Implementation
        @track wiredQuoteLineItemsResult;
    
        @wire(getQuoteLineItems, { quoteId: '$recordId' })
        wiredQuoteLineItems(result) {
            this.wiredQuoteLineItemsResult = result;
            const { data, error } = result;
    
            if (data) {
                this.isLoading = false;
                if (data.success) {
                    this.syncedQuoteId = data.syncedQuoteId;
                    this.isEditable = data.isEditable;
    
                    console.log('Synced Quote Id : ' + this.syncedQuoteId);
                    console.log('Is Editable : ' + this.isEditable);
    
                    // Process flat items for display
                    let flatItems = (data.quoteLineItems || []).map(item => {
                        return {
                            ...item,
                            ProductLink: item.Product2Id ? `/lightning/r/Product2/${item.Product2Id}/view` : null,
                            DiscountDisplay: item.Discount !== null && item.Discount !== undefined
                                ? item.Discount.toFixed(2) + '%'
                                : '0%',
                            isConfigurableBundle: item.ProductType === 'Bundle'  // New flag for bundle eligibility
                        };
                    });
    
                    // Build Tree Data for View All Modal
                    this.lineItems = this.buildHierarchy(flatItems);
                    this.allFlatItems = flatItems;
                    // Mark parents with existing children
                    const parentIds = new Set(this.allFlatItems.filter(i => i.ParentId).map(i => i.ParentId));
                    this.allFlatItems = this.allFlatItems.map(item => ({
                        ...item,
                        isBundleParent: parentIds.has(item.Id)
                    }));
    
                    // For displayed items on card, use flat list (preview)
                    this.displayedItems = flatItems.slice(0, MAX_DISPLAY_ROWS);
    
                    this.totalRecords = data.totalCount;
                    this.hasData = flatItems.length > 0;
    
                    if (!this.syncedQuoteId) {
                        this.errorMessage = data.message || 'No synced quote found for this Opportunity.';
                    } else {
                        this.errorMessage = null;
                    }
                } else {
                    this.errorMessage = data.message || 'An error occurred while loading data.';
                    this.hasData = false;
                }
            } else if (error) {
                console.error('Error loading quote line items:', error);
                this.errorMessage = 'Error loading Opportunity Products: ' +
                    (error.body?.message || error.message || 'Unknown error');
                this.hasData = false;
                this.isLoading = false;
            }
        }
    
        connectedCallback() {
            this.addEventListener('refresh', this.handleRefresh.bind(this));
        }
    
        @wire(CurrentPageReference)
        getPageRef(pageRef) {
            if (pageRef && pageRef.state && pageRef.state.c__reload === 'true') {
                console.log('Reload param detected - Cleaning URL and triggering reload');
    
                // Improved URL cleaning: Parse current search params, remove only c__reload, rebuild search
                const url = new URL(window.location.href);
                url.searchParams.delete('c__reload'); // Remove the specific param
                const cleanUrl = url.toString();
    
                // Apply the clean URL via replaceState
                if (window.history && window.history.replaceState) {
                    window.history.replaceState({}, '', cleanUrl);
                }
    
                // Delay to ensure history update applies, then hard reload
                setTimeout(() => {
                    //window.location.reload();
                    const oppUrl = `/lightning/r/Opportunity/${this.recordId}/view`;
                window.location.assign(oppUrl);
                }, 500); // Increased for stability; adjust if needed
            }
        }
    
        handleRefresh() {
            this.refreshData(); // your existing method
        }
        
        buildHierarchy(flatItems) {
            const itemMap = {};
            const roots = [];
    
            // Initialize map
            flatItems.forEach(item => {
                itemMap[item.Id] = { ...item, _children: [] };
            });
    
            // Build tree
            flatItems.forEach(item => {
                if (item.ParentId && itemMap[item.ParentId]) {
                    itemMap[item.ParentId]._children.push(itemMap[item.Id]);
                } else {
                    roots.push(itemMap[item.Id]);
                }
            });
    
            // Clean up empty children
            const cleanChildren = (nodes) => {
                nodes.forEach(node => {
                    if (node._children && node._children.length > 0) {
                        cleanChildren(node._children);
                    } else {
                        delete node._children;
                    }
                });
            };
            cleanChildren(roots);
    
            return roots;
        }
    
        get recordCountLabel() {
            if (this.totalRecords > MAX_DISPLAY_ROWS) {
                return MAX_DISPLAY_ROWS + '+';
            }
            return this.totalRecords.toString();
        }
    
        get showEmptyState() {
            return !this.isLoading && !this.hasData && !this.errorMessage && this.syncedQuoteId;
        }
    
        get showError() {
            return !this.isLoading && this.errorMessage && !this.syncedQuoteId;
        }
    
        get saveButtonLabel() {
            return this.isSaving ? 'Saving...' : 'Save';
        }
    
        get isSaveButtonDisabled() {
            return this.isSaving || this.isFormInvalid;
        }
    
        get itemCurrencyListPriceLabel() {
            return `List Price (${this.editedItem.CurrencyIsoCode || 'USD'})`;
        }
    
        get itemCurrencySalesPriceLabel() {
            return `Sales Price (${this.editedItem.CurrencyIsoCode || 'USD'})`;
        }
    
        get itemCurrencySubtotalLabel() {
            return `Subtotal (${this.editedItem.CurrencyIsoCode || 'USD'})`;
        }
    
        get itemCurrencyTotalPriceLabel() {
            return `Total Price (${this.editedItem.CurrencyIsoCode || 'USD'})`;
        }
    
        get viewAllModalClass() {
            const baseClass = 'slds-modal slds-fade-in-open slds-modal_large';
            return this.isEditModalOpen && this.isViewAllModalOpen ? `${baseClass} modal-blurred` : baseClass;
        }
    
        handleTitleClick() {
            this.openViewAllModal();
        }
    
        handleViewAll() {
            this.openViewAllModal();
        }
    
        handleAddProduct() {
            this.triggerAddProduct = true;
        }
    
        openViewAllModal() {
            if (this.syncedQuoteId) {
                this.isViewAllModalOpen = true;
            }
        }
    
        closeViewAllModal() {
            this.isViewAllModalOpen = false;
            // Refresh the entire Opportunity page
            //this.refreshOpportunityPage();
        }
    
        /**
         * Refresh the entire Opportunity record page.
         * Uses notifyRecordUpdateAvailable to trigger UI refresh.
         */
        refreshOpportunityPage() {
            // Notify the platform that the Opportunity record may have changed
            notifyRecordUpdateAvailable([{ recordId: this.recordId }]);
            // Also refresh the wire adapter data
            this.refreshData();
        }
    
        // handleViewItem(event) {
        //     const itemId = event.currentTarget.dataset.id;
        //     this.navigateToRecord(itemId, 'QuoteLineItem');
        // }
    
        navigateToRecord(recordId, objectApiName) {
            this[NavigationMixin.Navigate]({
                type: 'standard__recordPage',
                attributes: {
                    recordId: recordId,
                    objectApiName: objectApiName,
                    actionName: 'view'
                }
            });
        }
    
        // Handle Card Menu Actions (Edit/View)
        handleCardMenuSelect(event) {
            const action = event.detail.value;
            const itemId = event.currentTarget.dataset.id;
    
            if (action === 'edit') {
                this.openEditModal(itemId);
            } else if (action === 'view') {
                this.navigateToRecord(itemId, 'QuoteLineItem');
            }
        }
    
        handleDeleteItem(event) {
            const itemId = event.currentTarget.dataset.id;
            if (itemId) {
                this.handleDeleteRow(itemId);
            }
        }
    
        handleConfigureItem(event) {
            const itemId = event.currentTarget.dataset.id;
            if (itemId) {
                this.handleConfigureRow(itemId);
            }
        }
        // Kept for backward compatibility with onclick handlers in html if any specific ones remain
        handleEditItem(event) {
            const itemId = event.currentTarget.dataset.id;
            if (itemId) {
                this.openEditModal(itemId);
            } else {
                this.openEditModal(itemId);
            }
        }
    
        // Handle Datatable Row Actions
        handleRowAction(event) {
            const action = event.detail.action;
            const row = event.detail.row;
    
            switch (action.name) {
                case 'edit':
                    this.openEditModal(row.Id);
                    break;
                case 'delete':
                    this.handleDeleteRow(row.Id);
                    break;
                case 'configure':
                    this.handleConfigureRow(row.Id);
                    break;
                default:
                    break;
            }
        }
    
        openEditModal(itemId) {
            this.isSaving = false;
            this.isFormInvalid = false; // Reset for new modal session
            const item = this.allFlatItems.find(i => i.Id === itemId);
            if (item) {
                // Create a clone to edit
                this.editedItem = { ...item };
                this.isEditModalOpen = true;
            }
        }
    
        closeModal() {
            this.isEditModalOpen = false;
            this.editedItem = {};
            this.isSaving = false;
        }
    
        closeConfigureModal() {
            this.showFlow = false;
        }
    
        handleInputChange(event) {
            const field = event.target.dataset.field;
            let value = event.target.value;
    
            // Handle number fields
            if (field === 'UnitPrice' || field === 'Quantity' || field === 'Discount') {
                value = value === '' ? null : parseFloat(value);
            }
    
            this.editedItem[field] = value;
    
            // Perform real-time validation
            this.validateForm();
        }
    
        validateForm() {
            this.isFormInvalid = !this.checkValidity();
        }
    
        handleSave() {
            if (!this.checkValidity()) {
                return;
            }
    
            this.isSaving = true;
    
            console.log('this.editedItem', this.editedItem);
            console.log('this.editedItem.Id', this.editedItem.Id);
            console.log('this.editedItem.ProductName', this.editedItem.ProductName);
            console.log('this.editedItem.ProductDescription', this.editedItem.ProductDescription);
            console.log('this.editedItem.UnitPrice', this.editedItem.UnitPrice);
            console.log('this.editedItem.Quantity', this.editedItem.Quantity);
            console.log('this.editedItem.Discount', this.editedItem.Discount);
            updateQuoteLineItem({
                lineItemId: this.editedItem.Id,
                productName: this.editedItem.ProductName,
                productDescription: this.editedItem.ProductDescription,
                salesPrice: this.editedItem.UnitPrice,
                quantity: this.editedItem.Quantity,
                discount: this.editedItem.Discount
            })
    
                .then(result => {
                    if (result.success) {
                        this.showToast('Success', result.message, 'success');
    
                        // Optimistic Update
                        // const updatedItemIndex = this.allFlatItems.findIndex(i => i.Id === this.editedItem.Id);
                        // if (updatedItemIndex !== -1) {
                        //     const updatedItem = { ...this.allFlatItems[updatedItemIndex] };
    
                        //     // Update editable fields
                        //     updatedItem.ProductName = this.editedItem.ProductName;
                        //     updatedItem.ProductDescription = this.editedItem.ProductDescription;
                        //     updatedItem.UnitPrice = this.editedItem.UnitPrice;
                        //     updatedItem.Quantity = this.editedItem.Quantity;
                        //     updatedItem.Discount = this.editedItem.Discount;
    
                        //     // Recalculate derived fields
                        //     updatedItem.DiscountDisplay = updatedItem.Discount ? updatedItem.Discount / 100 : 0;
                        //     updatedItem.Subtotal = (updatedItem.UnitPrice || 0) * (updatedItem.Quantity || 0);
                        //     const discountFactor = updatedItem.Discount ? (1 - (updatedItem.Discount / 100)) : 1;
                        //     updatedItem.TotalPrice = updatedItem.Subtotal * discountFactor;
    
                        //     // Update array
                        //     this.allFlatItems[updatedItemIndex] = updatedItem;
                        //     this.allFlatItems = [...this.allFlatItems]; // Trigger reactivity
    
                        //     // Rebuild views
                        //     this.lineItems = this.buildHierarchy(this.allFlatItems);
                        //     this.displayedItems = this.allFlatItems.slice(0, MAX_DISPLAY_ROWS);
                        // }
                        //this.refreshData(); 
                        this.closeModal();
                        // Prevent overwriting optimistic values with stale server data caused by async pricing
                        this.refreshOpportunityPage();
                    } else {
                        this.showToast('Error', result.message, 'error');
                        this.isSaving = false;
                    }
                })
                .catch(error => {
                    console.error('Error updating line item:', error);
                    this.showToast('Error', 'Failed to update item: ' + (error.body?.message || error.message), 'error');
                    this.isSaving = false;
                });
        }
    
        handleDeleteRow(itemId) {
            this.isLoading = true;
            deleteQuoteLineItem({ lineItemId: itemId })
                .then(result => {
                    if (result.success) {
                        this.showToast('Success', result.message, 'success');
                        //this.refreshData();
                        this.refreshOpportunityPage();
                    } else {
                        this.showToast('Error', result.message, 'error');
                        this.isLoading = false;
                    }
                })
                .catch(error => {
                    console.error('Error deleting line item:', error);
                    this.showToast('Error', 'Failed to delete item: ' + (error.body?.message || error.message), 'error');
                    this.isLoading = false;
                });
        }
    
        handleConfigureRow(itemId) {
             const row = this.allFlatItems.find(r => r.Id === itemId);
             //if (row?.isBundleParent !== true) {
            if (!row.isConfigurableBundle) {
                //this.openEditModal(itemId);
                const evt = new ShowToastEvent({
                    title: 'Toast Notification Warning',
                    message: 'This is not bundle product so for this we can not configure',
                    duration: 5000,
                    type: 'warning',
                    variant: 'warning',
                    mode: 'dismissable'
                });
                this.dispatchEvent(evt);
                return;
            }
            this.configureLoading = true;
            this.isConfigureModalOpen = true;
            this.selectedLineItemId = itemId;
    
            getBundleConfiguration({ lineItemId: itemId, opportunityId: this.recordId })
                .then(result => {
                    if (result.success) {
                        this.configureParent = result.parent;
                        // Prepare bundleOptions
                        let options = [];
    
                        // Existing children
                        result.existingChildren.forEach(child => {
                            options.push({
                                key: child.Id, // Use Id for existing
                                isExisting: true,
                                Id: child.Id,
                                Product2Id: child.Product2Id,
                                ProductName: child.ProductName,
                                ProductDescription: child.ProductDescription,
                                ListPrice: child.ListPrice,
                                CurrencyIsoCode: child.CurrencyIsoCode,
                                Quantity: child.Quantity,
                                selected: true
                            });
                        });
    
                        // Potential options
                        result.potentialOptions.forEach(pot => {
                            options.push({
                                key: pot.ChildProductId, // Use Product2Id for potential
                                isExisting: false,
                                Id: null,
                                Product2Id: pot.ChildProductId,
                                ProductName: pot.ChildProductName,
                                ProductDescription: pot.ChildProductDescription, // Assume fetched
                                ListPrice: pot.ChildListPrice, // Assume fetched
                                CurrencyIsoCode: this.configureParent.CurrencyIsoCode, // Assume same
                                Quantity: 1,
                                selected: false
                            });
                        });
    
                        this.bundleOptions = options;
    
                        if (options.length === 0) {
                            // No options, fallback to edit
                            this.closeConfigureModal();
                            this.openEditModal(itemId);
                        }
                    } else {
                        this.showToast('Error', result.message, 'error');
                        this.closeConfigureModal();
                    }
                })
                .catch(error => {
                    console.error('Error loading bundle config:', error);
                    this.showToast('Error', 'Failed to load configuration.', 'error');
                    this.closeConfigureModal();
                })
                .finally(() => {
                    this.configureLoading = false;
                });
        }
    
        handleOptionCheckboxChange(event) {
            const key = event.target.dataset.key;
            const selected = event.target.checked;
            this.bundleOptions = this.bundleOptions.map(opt => {
                if (opt.key === key) {
                    return { ...opt, selected };
                }
                return opt;
            });
        }
    
        handleOptionQuantityChange(event) {
            const key = event.target.dataset.key;
            const quantity = parseFloat(event.target.value) || 1;
            this.bundleOptions = this.bundleOptions.map(opt => {
                if (opt.key === key) {
                    return { ...opt, Quantity: quantity };
                }
                return opt;
            });
        }
    
        handleSaveConfigure() {
            this.isConfigureSaving = true;
    
            // Prepare toAdd, toUpdate, toDelete
            let toAdd = [];
            let toUpdate = [];
            let toDelete = [];
    
            this.bundleOptions.forEach(opt => {
                if (opt.isExisting) {
                    if (!opt.selected) {
                        toDelete.push(opt.Id);
                    } else if (opt.Quantity !== this.findOriginalQuantity(opt.Id)) { // Assume we store originalQuantity or fetch
                        // Note: Need to track if quantity changed. For simplicity, assume always check against original.
                        // To implement properly, add originalQuantity to opt when preparing.
                        toUpdate.push({
                            lineItemId: opt.Id,
                            quantity: opt.Quantity
                        });
                    }
                } else {
                    if (opt.selected) {
                        toAdd.push({
                            product2Id: opt.Product2Id,
                            quantity: opt.Quantity,
                            parentLineItemId: this.selectedLineItemId
                        });
                    }
                }
            });
            // PART 2: Decide strategy – use new API for adding children
            // ────────────────────────────────────────────────
            if (toAdd.length > 0) {
                // We prefer the new atomic API for adding children
                // (especially if you want relationship + pricing in one call)
    
                // For simplicity → add one by one (you can later do bulk)
                const addPromises = toAdd.map(child => {
                    return this.addSingleChildUsingNewApi(
                        this.selectedLineItemId,     // parent
                        child.product2Id,
                        child.quantity
                        // You can pass startDate, endDate, periodBoundary if you collect them
                    );
                });
    
                Promise.all(addPromises)
                    .then(results => {
                        const allSuccess = results.every(r => r.success);
                        if (allSuccess) {
                            // Now handle updates + deletes with old method (or also migrate them)
                            return this.saveExistingChanges(toUpdate, toDelete);
                        } else {
                            throw new Error("Some children failed to add");
                        }
                    })
                    .then(() => {
                        this.showToast('Success', 'Bundle updated successfully', 'success');
                        this.closeConfigureModal();
                        //this.refreshData();
                        this.refreshOpportunityPage();
                    })
                    .catch(error => {
                        console.error(error);
                        this.showToast('Error', 'Failed to save bundle configuration', 'error');
                    })
                    .finally(() => {
                        this.isConfigureSaving = false;
                    });
    
            } else {
                saveBundleConfiguration({
                    quoteId: this.syncedQuoteId,
                    toAdd: toAdd,
                    toUpdate: toUpdate,
                    toDelete: toDelete
                })
                    .then(result => {
                        if (result.success) {
                            this.showToast('Success', 'Bundle configured successfully.', 'success');
                            this.closeConfigureModal();
                            //this.refreshData();
                            this.refreshOpportunityPage();
                        } else {
                            this.showToast('Error', result.message, 'error');
                        }
                    })
                    .catch(error => {
                        console.error('Error saving bundle:', error);
                        this.showToast('Error', 'Failed to save configuration.', 'error');
                    })
                    .finally(() => {
                        this.isConfigureSaving = false;
                    });
            }
        }
    
        closeConfigureModal() {
            this.isConfigureModalOpen = false;
            this.configureParent = {};
            this.bundleOptions = [];
            this.selectedLineItemId = null;
        }
    
        // Helper to find original quantity (add originalQuantity when preparing options)
        findOriginalQuantity(id) {
            // Implement based on allFlatItems or refetch if needed
            const item = this.allFlatItems.find(i => i.Id === id);
            return item ? item.Quantity : 1;
        }
    
        handleFlowStatus(event) {
            console.log('event.detail=>', JSON.stringify(event.detail));
            console.log('event.detail.status=>', event.detail.status);
            console.log('event.detail.statusMessage=>', event.detail.statusMessage);
            console.log('event.detail.outputValues=>', event.detail.outputValues);
            // if (event.detail.status === 'FINISHED' || event.detail.status === 'ERROR') {
            //     this.showFlow = false;
            //     // Optional: Refresh the products list after configuration
            //     this.template.querySelector('c-synced-quote-products-card')?.refreshData();
            // }
        }
    
        /**
         * Add a single child product to the bundle using the new centralized API.
         * The Apex service automatically handles Term-Defined vs One-Time products:
         *   - Term-Defined: Includes SubscriptionTerm, StartDate, PeriodBoundary
         *   - One-Time: These fields are explicitly set to null
         * 
         * @param parentLineItemId - Parent QuoteLineItem ID
         * @param product2Id - Child Product2 ID
         * @param quantity - Quantity to add
         * @param subscriptionTerm - Optional subscription term (for Term-Defined)
         * @param startDate - Optional start date (for Term-Defined)
         * @param periodBoundary - Optional period boundary (for Term-Defined)
         * @returns Promise with result object
         */
        addSingleChildUsingNewApi(parentLineItemId, product2Id, quantity, subscriptionTerm = null, startDate = null, periodBoundary = null) {
            return addChildToBundle({
                parentQuoteLineId: parentLineItemId,
                product2Id: product2Id,
                pricebookEntryId: null, // Let the service resolve this
                quantity: quantity,
                startDate: startDate,
                endDate: null,
                periodBoundary: periodBoundary
                // Note: subscriptionTerm is handled automatically by the service based on product type
            });
        }
    
        /**
         * Save existing changes (updates and deletes) using the bundle configuration API.
         * @param toUpdate - Array of update objects {lineItemId, quantity}
         * @param toDelete - Array of line item IDs to delete
         * @returns Promise
         */
        saveExistingChanges(toUpdate, toDelete) {
            if (toUpdate.length === 0 && toDelete.length === 0) {
                return Promise.resolve({ success: true });
            }
    
            return saveBundleConfiguration({
                quoteId: this.syncedQuoteId,
                toAdd: [], // Already handled by addSingleChildUsingNewApi
                toUpdate: toUpdate,
                toDelete: toDelete
            });
        }
    
        checkValidity() {
            const unitPriceCmp = this.template.querySelector('lightning-input[data-field="UnitPrice"]');
            if (unitPriceCmp) {
                const unitPrice = parseFloat(this.editedItem.UnitPrice);
                const listPrice = parseFloat(this.editedItem.ListPrice);
    
                if (unitPrice < listPrice) {
                    unitPriceCmp.setCustomValidity('Sales Price cannot be less than the List Price.');
                } else {
                    unitPriceCmp.setCustomValidity('');
                }
                unitPriceCmp.reportValidity();
            }
    
            const allValid = [...this.template.querySelectorAll('lightning-input, lightning-textarea')]
                .reduce((validSoFar, inputCmp) => {
                    inputCmp.reportValidity();
                    return validSoFar && inputCmp.checkValidity();
                }, true);
            return allValid;
        }
    
        showToast(title, message, variant) {
            this.dispatchEvent(
                new ShowToastEvent({
                    title: title,
                    message: message,
                    variant: variant
                })
            );
        }
    
        refreshData() {
            this.isLoading = true;
            refreshApex(this.wiredQuoteLineItemsResult)
                .finally(() => {
                    this.isLoading = false;
                });
        }
    }