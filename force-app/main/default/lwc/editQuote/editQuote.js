import { LightningElement, api, track, wire } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import getQuoteById from '@salesforce/apex/QuoteController.getEditQuoteById';
import updateQuote from '@salesforce/apex/QuoteController.updateQuote';
import syncQuoteLineItems from '@salesforce/apex/QuoteController.syncQuoteLineItems';
import getQuoteLineItems from '@salesforce/apex/QuoteLineItemController.getQuoteLineItems';
import getProductsFromPricebook from '@salesforce/apex/ProductSelectionController.getProductsFromPricebook';
import getAllOpportunityLineItems from '@salesforce/apex/ProductSelectionController.getAllOpportunityLineItems';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { RefreshEvent } from 'lightning/refresh';
import { CurrentPageReference } from 'lightning/navigation';
import { CloseActionScreenEvent } from 'lightning/actions';
import getProfileName from '@salesforce/apex/UpdateCompanyFocusListAction.getProfileName';//Gaurav

const QUOTE_LINE_ITEM_COLUMNS = [
    { label: 'Product Name', fieldName: 'ProductName', type: 'text' },
    { label: 'Product Code', fieldName: 'ProductCode', type: 'text' },
    {
        label: 'List Price',
        fieldName: 'FormattedListPrice',
        type: 'text',
        cellAttributes: { alignment: 'left' }
    },
    { label: 'Product Description', fieldName: 'ProductDescription', type: 'text' },
    { label: 'Product Family', fieldName: 'ProductFamily', type: 'text' }
];

const PRODUCT_COLUMNS = [
    { label: 'Product Name', fieldName: 'ProductName', type: 'text' },
    { label: 'Product Code', fieldName: 'ProductCode', type: 'text' },
    {
        label: 'List Price',
        fieldName: 'ListPrice',
        type: 'currency',
        typeAttributes: {
            currencyCode: { fieldName: 'CurrencyIsoCode' },
            currencyDisplayAs: 'code',
            value: { fieldName: 'ListPrice' }
        },
        cellAttributes: {
            alignment: 'left'
        }
    },
    { label: 'Product Description', fieldName: 'ProductDescription', type: 'text' },
    { label: 'Product Family', fieldName: 'ProductFamily', type: 'text' }
];

export default class QuoteEditQuickAction extends NavigationMixin(LightningElement) {
    isLoaded = false;
    @track modalTitle = 'Edit Quote';
    @track totalPrice = 0;
    @track isStep1 = true;
    @track isStep2 = false;
    @track isStep3 = false;
    @track quoteData = {};
    @track currentStep = '1';
    @track quoteId = null;
    @track pricebookName = null;
    @track Pricebook2Id = null;
    @track savedStep3State = null;
    @track deletedClonedItems = new Set(); 
    @track allActualQuoteLineItems = [];
    @track stateOptions = [
        { label: '--None--', value: '' },
        { label: 'Alabama', value: 'Alabama' },
        { label: 'Alaska', value: 'Alaska' },
        { label: 'American Samoa', value: 'American Samoa' },
        { label: 'Arizona', value: 'Arizona' },
        { label: 'Arkansas', value: 'Arkansas' },
        { label: 'California', value: 'California' },
        { label: 'Colorado', value: 'Colorado' },
        { label: 'Connecticut', value: 'Connecticut' },
        { label: 'Delaware', value: 'Delaware' },
        { label: 'District of Columbia', value: 'District of Columbia' },
        { label: 'Florida', value: 'Florida' },
        { label: 'Georgia', value: 'Georgia' },
        { label: 'Guam', value: 'Guam' },
        { label: 'Hawaii', value: 'Hawaii' },
        { label: 'Idaho', value: 'Idaho' },
        { label: 'Illinois', value: 'Illinois' },
        { label: 'Indiana', value: 'Indiana' },
        { label: 'Iowa', value: 'Iowa' },
        { label: 'Kansas', value: 'Kansas' },
        { label: 'Kentucky', value: 'Kentucky' },
        { label: 'Louisiana', value: 'Louisiana' },
        { label: 'Maine', value: 'Maine' },
        { label: 'Maryland', value: 'Maryland' },
        { label: 'Massachusetts', value: 'Massachusetts' },
        { label: 'Michigan', value: 'Michigan' },
        { label: 'Minnesota', value: 'Minnesota' },
        { label: 'Mississippi', value: 'Mississippi' },
        { label: 'Missouri', value: 'Missouri' },
        { label: 'Montana', value: 'Montana' },
        { label: 'Nebraska', value: 'Nebraska' },
        { label: 'Nevada', value: 'Nevada' },
        { label: 'New Hampshire', value: 'New Hampshire' },
        { label: 'New Jersey', value: 'New Jersey' },
        { label: 'New Mexico', value: 'New Mexico' },
        { label: 'New York', value: 'New York' },
        { label: 'North Carolina', value: 'North Carolina' },
        { label: 'North Dakota', value: 'North Dakota' },
        { label: 'Ohio', value: 'Ohio' },
        { label: 'Oklahoma', value: 'Oklahoma' },
        { label: 'Oregon', value: 'Oregon' },
        { label: 'Pennsylvania', value: 'Pennsylvania' },
        { label: 'Puerto Rico', value: 'Puerto Rico' },
        { label: 'Rhode Island', value: 'Rhode Island' },
        { label: 'South Carolina', value: 'South Carolina' },
        { label: 'South Dakota', value: 'South Dakota' },
        { label: 'Tennessee', value: 'Tennessee' },
        { label: 'Texas', value: 'Texas' },
        { label: 'US Virgin Islands', value: 'US Virgin Islands' },
        { label: 'Utah', value: 'Utah' },
        { label: 'Vermont', value: 'Vermont' },
        { label: 'Virginia', value: 'Virginia' },
        { label: 'Washington', value: 'Washington' },
        { label: 'West Virginia', value: 'West Virginia' },
        { label: 'Wisconsin', value: 'Wisconsin' },
        { label: 'Wyoming', value: 'Wyoming' }
    ];

    @track selectedQuoteLineItems = [];
    @track selectedAvailableProducts = [];
    @track quoteItems = [];
    @track error;
    @track modifiedItems = [];
    @track isLoading = false;
    @track noData = false;
    @track searchKey = '';
    @track quoteLineItems = [];
    @track allQuoteLineItems = [];
    @track filteredQuoteLineItems = [];
    @track availableProducts = [];
    @track allAvailableProducts = [];
    @track filteredProducts = [];
    @track quoteLineItemIds = new Set();
    quoteLineItemColumns = QUOTE_LINE_ITEM_COLUMNS;
    productColumns = PRODUCT_COLUMNS;
    @track isSearching = false;
    @track hasLoadedAllQuoteLineItems = false;
    newProductRowLimit = 500;
    newProductRowOffSet = 0;
    quoteLineItemRowLimit = 500;
    quoteLineItemRowOffSet = 0;
    enableQuoteLineItemLoadMore = true;
    @track deselectedQuoteLineItemsSet = new Set();
    @track selectedQuoteLineItemsSet = new Set();
    @track selectedAvailableProductsSet = new Set();
    @track editedQuoteItems = [];
    @track isQuoteLineItemCreated = false;
    @track activeSections = ['quoteLineItems', 'newProducts'];
    @track isReviewModalOpen = false;
    @track reviewComment = '';
    wireRecordId;
    currectRecordId;
    isSystemAdmin = false;
    restrictedProductNames = ['Customization'];

    @wire(CurrentPageReference)
    getStateParameters(currentPageReference) {
        if (currentPageReference) {
            this.wireRecordId = currentPageReference.state.recordId;
        }
    }

    @api set recordId(value) {
        this.currectRecordId = value;
    }

    get recordId() {
        return this.currectRecordId;
    }

    get isStep1() {
        return this.currentStep === '1';
    }
    get isStep2() {
        return this.currentStep === '2';
    }
    get isStep3() {
        return this.currentStep === '3';
    }

    async connectedCallback() {
        this.updateHostDataAttribute();
        document.addEventListener('click', this.closeDropdowns.bind(this));
        await this.checkSystemAdmin();
        await this.initializeDefaultValues();
        await this.loadInitialQuoteLineItems();
        await this.loadInitialAvailableProducts();
    }

    disconnectedCallback() {
        document.removeEventListener('click', this.closeDropdowns.bind(this));
    }

    async checkSystemAdmin() {
        try {
            const profile = await getProfileName();
            console.log('User Profile: ', profile);
            this.isSystemAdmin = (profile === 'System Administrator' || profile === 'RLM System Admin');
            console.log('Is System Admin? ', this.isSystemAdmin);
        } catch (error) {
            console.error('Error fetching profile name: ', error);
            this.isSystemAdmin = false;
        }
    }

    calculateTotalQuotePrice() {
        this.totalPrice = this.quoteItems.reduce((sum, item) => {
            return sum + (parseFloat(item.totalPrice) || 0);
        }, 0).toFixed(2);
    }

    async initializeDefaultValues() {
        try {
            this.isLoading = true;
            const quote = await getQuoteById({ quoteId: this.wireRecordId });
            if (!quote || !quote.Id) {
                this.showToast('Error', 'Quote not found.', 'error');
                return;
            }

            this.quoteData = {
                Id: quote.Id,
                opportunityName: quote.Opportunity?.Name,
                accountName: quote.QuoteAccount?.Name,
                endCustomerId: quote.End_Customer__c,
                endCustomer: quote.End_Customer__r.Name,
                OpportunityId: quote.OpportunityId,
                AccountId: quote.QuoteAccountId,
                Name: quote.Name,
                ExpirationDate: quote.ExpirationDate ? new Date(quote.ExpirationDate).toISOString().split('T')[0] : null,
                Status: quote.Status,
                Review_Requested_for__c: quote.Review_Requested_for__c || '',
                Additional__c: quote.Additional__c,
                Lump_Sum_Discount__c: quote.Lump_Sum_Discount__c,
                Discount_Display_Type__c: quote.Discount_Display_Type__c || '',
                ContactId: quote.ContactId,
                BillingName: quote.BillingName,
                BillingCountry: quote.BillingCountry,
                BillingStreet: quote.BillingStreet,
                BillingCity: quote.BillingCity,
                BillingState: quote.BillingState || '',
                BillingPostalCode: quote.BillingPostalCode,
                ShippingName: quote.ShippingName,
                ShippingCountry: quote.ShippingCountry,
                ShippingStreet: quote.ShippingStreet,
                ShippingCity: quote.ShippingCity,
                ShippingState: quote.ShippingState || '',
                ShippingPostalCode: quote.ShippingPostalCode,
                Pricebook2Id: quote.Pricebook2Id,
                pricebookName: quote.Pricebook2?.Name,
                CurrencyIsoCode: quote.CurrencyIsoCode || 'USD'
            };
            this.quoteId = quote.Id;
            this.pricebookName = quote.Pricebook2?.Name || null;
            this.Pricebook2Id = quote.Pricebook2Id;
            if (!this.isReviewModalOpen) {
                this.reviewComment = this.quoteData.Review_Requested_for__c;
            }
            await new Promise(resolve => requestAnimationFrame(resolve));
            this.prepopulateFormFields();
        } catch (error) {
            this.showToast('Error', 'Failed to load Quote details: ' + this.reduceErrors(error), 'error');
        } finally {
            this.isLoading = false;
        }
    }

    prepopulateFormFields() {
        const form = this.template.querySelector('lightning-record-edit-form');
        if (form) {
            const fields = form.querySelectorAll('lightning-input-field');
            fields.forEach(field => {
                const fieldName = field.fieldName;
                if (this.quoteData[fieldName] !== undefined) {
                    field.value = this.quoteData[fieldName];
                }
            });
        }
    }

    closeModal() {
        this.dispatchEvent(new RefreshEvent());
        this.dispatchEvent(new CloseActionScreenEvent());
    }

    handleSuccess(event) {
        this.quoteId = event.detail.id;
        this.dispatchEvent(
            new ShowToastEvent({
                title: 'Success',
                message: 'Quote updated successfully!',
                variant: 'success'
            })
        );
        this.dispatchEvent(new CustomEvent('success', { detail: this.quoteId }));
        this.closeModal();
    }

    goToStep1() {
        this.modalTitle = 'Edit Quote';
        this.isStep1 = true;
        this.isStep2 = false;
        this.isStep3 = false;
        this.updateHostDataAttribute();
        this.currentStep = '1';
        this.initializeDefaultValues();
    }

    async goToStep2() {
        this.modalTitle = 'Quote Line Items';
        if (!this.quoteData.Name || this.quoteData.Name.trim() === '') {
            this.showErrorToast({ body: { message: 'Quote Name is required' } });
            return;
        }
        this.isLoading = true;
        try {
            const stateToRestore = this.savedStep3State ? {
                selectedAvailableProductsSet: new Set(this.savedStep3State.selectedAvailableProductsSet),
                deselectedQuoteLineItemsSet: new Set(this.savedStep3State.deselectedQuoteLineItemsSet),
                selectedQuoteLineItemsSet: new Set(this.savedStep3State.selectedQuoteLineItemsSet),
                deletedClonedItems: this.savedStep3State.deletedClonedItems
                    ? new Set(this.savedStep3State.deletedClonedItems)
                    : new Set(this.deletedClonedItems || [])
            } : null;

            this.isStep1 = false;
            this.isStep2 = true;
            this.isStep3 = false;
            this.currentStep = '2';
            this.updateHostDataAttribute();
            this.saveFormValuesToQuoteData();
            await this.saveQuoteAndContinue();

            const loadPromises = [
                this.hasLoadedAllQuoteLineItems ? Promise.resolve() : this.loadInitialQuoteLineItems(),
                this.loadInitialAvailableProducts()
            ];
            await Promise.all(loadPromises);
            if (stateToRestore) {
                this.selectedAvailableProductsSet = stateToRestore.selectedAvailableProductsSet;
                this.deselectedQuoteLineItemsSet = stateToRestore.deselectedQuoteLineItemsSet;
                this.selectedQuoteLineItemsSet = stateToRestore.selectedQuoteLineItemsSet;
                this.deletedClonedItems = stateToRestore.deletedClonedItems;
            }
            this.selectedQuoteLineItems = Array.from(this.selectedQuoteLineItemsSet);
            this.selectedAvailableProducts = Array.from(this.selectedAvailableProductsSet);
            this.activeSections = ['quoteLineItems', 'newProducts'];
        } catch (error) {
            console.error('Error in goToStep2:', error);
            this.showErrorToast({ body: { message: 'Failed to load Step 2: ' + this.reduceErrors(error) } });
        } finally {
            this.isLoading = false;
        }
    }

    async saveQuoteAndContinue() {
        try {
            if (!this.quoteData.Pricebook2Id) {
                this.showErrorToast({ body: { message: 'Pricebook is not set for the Quote.' } });
                return;
            }
            if (!this.quoteData.Name) {
                this.showErrorToast({ body: { message: 'Quote Name is required' } });
                return;
            }
            const quoteId = await updateQuote({quoteData: this.quoteData,quoteId: this.quoteId });
            this.quoteId = quoteId;
            await this.initializeDefaultValues();
            this.currentStep = '2';
            this.showSuccessToast();
        } catch (error) {
            console.error('Error during save and continue:', error);
            this.showErrorToast(error);
        }
    }

    async updateQuote() {
        try {
            this.saveFormValuesToQuoteData();
            if (!this.quoteData.Name || this.quoteData.Name.trim() === '') {
                this.showErrorToast({ body: { message: 'Quote Name is required' } });
                return;
            }
            if (!this.quoteData.Pricebook2Id) {
                this.showErrorToast({ body: { message: 'Pricebook is not set for the Quote.' } });
                return;
            }
            const quoteId = await updateQuote({
                quoteData: this.quoteData,
                quoteId: this.quoteId
            });
            this.quoteId = quoteId;
            this.showSuccessToast();
            this.dispatchEvent(new CustomEvent('success', { detail: quoteId }));
            this.closeModal();
        } catch (error) {
            this.showErrorToast(error);
        }
    }

    showSuccessToast() {
        this.dispatchEvent(
            new ShowToastEvent({
                title: 'Success',
                message: 'Quote updated successfully!',
                variant: 'success'
            })
        );
    }

    showErrorToast(error) {
        this.dispatchEvent(
            new ShowToastEvent({
                title: 'Error',
                message: error.body ? error.body.message : 'An error occurred while saving the quote.',
                variant: 'error'
            })
        );
    }

    goToStep3() {
        this.savedStep3State = {
            quoteItems: JSON.parse(JSON.stringify(this.quoteItems)),
            editedQuoteItems: JSON.parse(JSON.stringify(this.editedQuoteItems)),
            selectedQuoteLineItemsSet: new Set(this.selectedQuoteLineItemsSet),
            selectedAvailableProductsSet: new Set(this.selectedAvailableProductsSet),
            deselectedQuoteLineItemsSet: new Set(this.deselectedQuoteLineItemsSet),
            deletedClonedItems: this.deletedClonedItems ? new Set(this.deletedClonedItems) : new Set(),
            qliIdToOliIdMap: this._qliIdToOliIdMap ? new Map(this._qliIdToOliIdMap) : new Map()
        };
        this._qliIdToOliIdMap = this.savedStep3State.qliIdToOliIdMap;
        this.modalTitle = 'Edit Quote Line Items';
        this.isStep1 = false;
        this.isStep2 = false;
        this.isStep3 = true;
        this.updateHostDataAttribute();
        this.currentStep = '3';
        this.loadQuoteLineItems();
    }

    updateHostDataAttribute() {
        if (this.isStep2) {
            this.template.host.setAttribute('data-step2', '');
        } else {
            this.template.host.removeAttribute('data-step2');
        }
    }

    submitQuote() {
        this.isLoading = true;
        if (!this.validateDescriptions()) {
            this.isLoading = false;
            this.showNotification('Error', 'Description is required for all quote line items.', 'error');
            return;
        }
        // Block submission of an ASC line with zero CQLs backing it
        const ascValidation = this.validateAscHasCqls();
        if (!ascValidation.valid) {
            this.isLoading = false;
            this.showNotification('Validation Error', ascValidation.message, 'error');
            return;
        }
        if (!this.quoteId) {
            this.isLoading = false;
            this.showNotification('Error', 'No quote found. Please save the quote first.', 'error');
            return;
        }
        if (!this.quoteData.Pricebook2Id) {
            this.isLoading = false;
            this.showNotification('Error', 'Pricebook is not set for the Quote.', 'error');
            return;
        }
        if (this.quoteItems.length === 0) {
            this.isLoading = false;
            this.showNotification('Error', 'No quote line items to submit.', 'error');
            return;
        }
        const hasDiscountedItems = this.quoteItems.some(item => {
            const listPrice = parseFloat(item.listPrice);
            const proposedPrice = parseFloat(item.salesPrice);
            const discount = item.discount === '-' ? 0 : parseFloat(item.discount);
            const priceAfterDiscount = discount ? proposedPrice - (proposedPrice * (discount / 100)) : proposedPrice;
            return (
                !isNaN(listPrice) &&
                !isNaN(proposedPrice) &&
                !isNaN(discount) &&
                discount > 0 &&
                priceAfterDiscount < listPrice
            );
        });
        const hasCustomizationDiscountIssue = this.quoteItems.some(item => {
            const salesPrice = parseFloat(item.salesPrice) || 0;
            const discount = item.discount === '-' || item.discount == null ? 0 : parseFloat(item.discount);
            const finalPricePerUnit = discount > 0
                ? salesPrice * (1 - discount / 100)
                : salesPrice;

            let basePriceToCompare = parseFloat(item.listPrice) || 0;

            const isCustomizationLine =
                item.Customization_Line_Item__c === true ||
                (item.Customization_line_item_price__c != null && item.Customization_line_item_price__c !== '');

            if (isCustomizationLine && item.Customization_line_item_price__c != null) {
                basePriceToCompare = parseFloat(item.Customization_line_item_price__c);
            }
            return finalPricePerUnit < basePriceToCompare;
        });

        let totalListPrice = 0;
        let totalSalesPrice = 0;
        this.quoteItems.forEach(item => {
            if (item.listPrice) {
                totalListPrice += parseFloat(item.listPrice);
            }
            if (item.actualprice) {
                totalSalesPrice += parseFloat(item.actualprice);
            }
        });
        const isNotProfitable = totalListPrice > totalSalesPrice;
        if (hasDiscountedItems || hasCustomizationDiscountIssue || isNotProfitable) {
            this.isReviewModalOpen = true;
            this.isLoading = false;
            return;
        }
        this.processQuoteSubmission();
    }

    validateDescriptions() {
        let isValid = true;
        this.quoteItems.forEach((item, index) => {
            if (!item.productDescription || item.productDescription.trim() === '') {
                isValid = false;
                const textarea = this.template.querySelector(`lightning-textarea[data-id="${item.id}"][data-field="productDescription"]`);
                if (textarea) {
                    textarea.setCustomValidity('Description is required.');
                    textarea.reportValidity();
                }
            } else {
                const textarea = this.template.querySelector(`lightning-textarea[data-id="${item.id}"][data-field="productDescription"]`);
                if (textarea) {
                    textarea.setCustomValidity('');
                    textarea.reportValidity();
                }
            }
        });
        return isValid;
    }

    async processQuoteSubmission() {
        try {
            console.log('[submit] quoteItems:', JSON.stringify(this.quoteItems.map(i => ({
                id: i.id, qliId: i.qliId, oliId: i.oliId,
                productName: i.productName, isCloned: i.isCloned,
                order: i.order
            }))));
            console.log('[submit] allActualQuoteLineItems:', JSON.stringify(this.allActualQuoteLineItems.map(i => ({
                Id: i.Id, Product2Id: i.Product2Id, ProductName: i.ProductName
            }))));
            console.log('[submit] deselectedQuoteLineItemsSet:', Array.from(this.deselectedQuoteLineItemsSet));
            console.log('[submit] deletedClonedItems:', Array.from(this.deletedClonedItems || []));

            const hasChanges = (item) => {
                const initial = item.initialValues || {};
                return (
                    parseFloat(item.salesPrice) !== parseFloat(initial.salesPrice) ||
                    parseInt(item.quantity, 10) !== parseInt(initial.quantity, 10) ||
                    (item.discount === '-' ? null : parseFloat(item.discount)) !== (initial.discount === '-' ? null : parseFloat(initial.discount)) ||
                    (item.productDescription || '') !== (initial.productDescription || '') ||
                    (item.productName || '') !== (initial.productName || '') ||
                    item.order !== initial.order
                );
            };

            const allActualQLIIds = new Set(this.allActualQuoteLineItems.map(item => item.Id));

            const sortedQuoteItems = [...this.quoteItems].sort((a, b) => {
                return (parseInt(a.order, 10) || 0) - (parseInt(b.order, 10) || 0);
            });
            sortedQuoteItems.forEach((item, index) => {
                item.order = index + 1;
            });

            const itemsToUpdate = sortedQuoteItems
                .filter(item => {
                    const resolvedQliId = item.qliId;
                    return resolvedQliId
                        && !resolvedQliId.startsWith('CLONE_')
                        && allActualQLIIds.has(resolvedQliId)
                        && !this.deselectedQuoteLineItemsSet.has(item.id)
                        && !this.deselectedQuoteLineItemsSet.has(resolvedQliId);
                })
                .map(item => {
                    const resolvedQliId = item.qliId;
                    const salesPrice = parseFloat(item.salesPrice);
                    const discount = item.discount === '-' ? null : parseFloat(item.discount);
                    if (discount !== null && (isNaN(discount) || discount < 0 || discount > 100)) {
                        throw new Error(`Invalid discount for product: ${item.productName}. Discount must be between 0 and 100.`);
                    }
                    return {
                        Id: resolvedQliId,
                        QuoteId: this.quoteId,
                        Product2Id: item.Product2Id,
                        PricebookEntryId: item.PricebookEntryId,
                        productName: item.productName,
                        UnitPrice: salesPrice,
                        Quantity: parseInt(item.quantity, 10) || 1,
                        Discount: discount,
                        productDescription: item.productDescription || '',
                        orderNumber: item.order,
                        isCloned: item.isCloned || false,
                        OpportunityLineItemId: item.oliId || null,
                    };
                });

            const itemsToInsert = sortedQuoteItems
                .filter(item => {
                    const resolvedQliId = item.qliId;
                    const isNewItem = !resolvedQliId || !allActualQLIIds.has(resolvedQliId);
                    return isNewItem
                        && !this.deselectedQuoteLineItemsSet.has(item.id);
                })
                .map(item => {
                    const salesPrice = parseFloat(item.salesPrice);
                    if (!item.PricebookEntryId || !item.PricebookEntryId.startsWith('01u')) {
                        throw new Error(`Invalid PricebookEntryId for product: ${item.productName}`);
                    }
                    const discount = item.discount === '-' ? null : parseFloat(item.discount);
                    if (discount !== null && (isNaN(discount) || discount < 0 || discount > 100)) {
                        throw new Error(`Invalid discount for product: ${item.productName}. Discount must be between 0 and 100.`);
                    }
                    return {
                        QuoteId: this.quoteId,
                        Product2Id: item.Product2Id,
                        PricebookEntryId: item.PricebookEntryId,
                        productName: item.productName,
                        UnitPrice: salesPrice,
                        Quantity: parseInt(item.quantity, 10) || 1,
                        Discount: discount,
                        productDescription: item.productDescription || '',
                        orderNumber: item.order,
                        isCloned: item.isCloned || false,
                        OpportunityLineItemId: item.oliId || null,
                    };
                });

            // ─── MOVED UP: Build deselectedQliIds BEFORE activeQliIds ───────────────
            const deselectedQliIds = new Set();
            this.deselectedQuoteLineItemsSet.forEach(deselectedId => {
                const matchedItem = this.allQuoteLineItems.find(
                    item => item.Id === deselectedId && item.IsOpportunityLineItem && item._matchedQliId
                );
                if (matchedItem) {
                    deselectedQliIds.add(matchedItem._matchedQliId);
                }
                if (allActualQLIIds.has(deselectedId)) {
                    deselectedQliIds.add(deselectedId);
                }
            });
            (this.deletedClonedItems || new Set()).forEach(deletedId => {
                if (allActualQLIIds.has(deletedId)) {
                    deselectedQliIds.add(deletedId);
                }
                const matchedItem = this.allQuoteLineItems.find(
                    item => item.Id === deletedId && item._matchedQliId
                );
                if (matchedItem) {
                    deselectedQliIds.add(matchedItem._matchedQliId);
                }
            });

            // ─── FIXED: activeQliIds now uses Product2Id fallback ───────────────────
            const activeQliIds = new Set(
                sortedQuoteItems
                    .filter(item => !this.deselectedQuoteLineItemsSet.has(item.id))
                    .flatMap(item => {
                        const ids = [];
                        if (item.qliId) ids.push(item.qliId);
                        // Fallback: protect actual QLIs that match by Product2Id
                        // This covers OLI-backed items and newly selected products
                        // whose qliId may be null at submission time
                        const matchedActual = this.allActualQuoteLineItems.find(
                            a => a.Product2Id === item.Product2Id && !deselectedQliIds.has(a.Id)
                        );
                        if (matchedActual) ids.push(matchedActual.Id);
                        return ids;
                    })
            );

            const updateQliIds = new Set(itemsToUpdate.map(i => i.Id));

            // ─── itemsToDelete: truly inactive or explicitly deselected ─────────────
            const itemsToDelete = this.allActualQuoteLineItems
                .filter(item => {
                    const shouldDelete =
                        !activeQliIds.has(item.Id) ||
                        deselectedQliIds.has(item.Id);
                    if (shouldDelete && updateQliIds.has(item.Id)) {
                        console.warn('[submit] PREVENTED duplicate: QLI', item.Id, 'was in both delete and update lists');
                        return false;
                    }
                    return shouldDelete;
                })
                .map(item => item.Id)
                .filter((id, index, self) => self.indexOf(id) === index); // deduplicate

            await syncQuoteLineItems({
                quoteId: this.quoteId,
                itemsToInsert: itemsToInsert,
                itemsToUpdate: itemsToUpdate,
                itemsToDelete: itemsToDelete
            });

            this.showNotification('Success', 'Quote line items updated successfully.', 'success');
            this.isQuoteLineItemCreated = true;
            this.savedStep3State = null;
            this.closeModal();
            this[NavigationMixin.Navigate]({
                type: 'standard__recordPage',
                attributes: {
                    recordId: this.quoteId,
                    objectApiName: 'Quote',
                    actionName: 'view'
                }
            });
        } catch (error) {
            this.isLoading = false;
            const errorMessage = this.reduceErrors(error);
            console.error('Error in processQuoteSubmission:', errorMessage, error);
            try {
                const validationResult = JSON.parse(errorMessage);
                if (validationResult.errors && Array.isArray(validationResult.errors)) {
                    let errorMsg = 'The following products have validation errors:\n\n';
                    validationResult.errors.forEach((err, index) => {
                        errorMsg += `${index + 1}. ${err.productName}: ${err.errorMessage}\n`;
                    });
                    this.showNotification('Validation Error', errorMsg, 'error');
                    return;
                }
            } catch (parseError) {
            }

            if (errorMessage.includes('FIELD_CUSTOM_VALIDATION_EXCEPTION') &&
                errorMessage.includes('Proposed Price can not be less than List Price')) {
                let productName = 'Unknown Product';
                const rowMatch = errorMessage.match(/row (\d+)/i);
                if (rowMatch && rowMatch[1]) {
                    const rowIndex = parseInt(rowMatch[1], 10);
                    if (this.quoteItems[rowIndex]) {
                        productName = this.quoteItems[rowIndex].productName;
                    }
                }
                this.showNotification('Validation Error',
                    `Proposed Price cannot be less than List Price for product: ${productName}.`,
                    'error');
            } else {
                this.showNotification('Error', 'Failed to update quote line items: ' + errorMessage, 'error');
            }
        }
    }

    async handleReviewCommentSubmit() {
        if (!this.reviewComment.trim()) {
            this.showNotification('Error', 'Please enter a review comment.', 'error');
            return;
        }
        this.isLoading = true;
        try {
            this.quoteData.Review_Requested_for__c = this.reviewComment;
            await updateQuote({
                quoteData: {
                    ...this.quoteData,
                    Review_Requested_for__c: this.reviewComment
                },
                quoteId: this.quoteId
            });
            this.isReviewModalOpen = false;
            this.reviewComment = this.quoteData.Review_Requested_for__c;
            this.isLoaded = false;
            await this.processQuoteSubmission();
        } catch (error) {
            this.isLoading = false;
            this.showNotification('Error', 'Failed to save root cause: ' + this.reduceErrors(error), 'error');
        }
    }

    handleReviewModalCancel() {
        this.isReviewModalOpen = false;
        this.isLoading = false;
        this.isLoaded = false;
    }

    handleReviewCommentChange(event) {
        this.reviewComment = event.target.value;
    }

    saveFormValuesToQuoteData() {
        const form = this.template.querySelector('lightning-record-edit-form');
        if (form) {
            const inputFields = form.querySelectorAll('lightning-input-field');
            inputFields.forEach(field => {
                const fieldName = field.fieldName;
                const value = field.value;
                if (value !== undefined && fieldName && fieldName !== 'OpportunityId' && fieldName !== 'Pricebook2Id') {
                    this.quoteData[fieldName] = value;
                }
            });
        }
    }

    loadQuoteLineItems() {
        this.isLoading = true;
        const userEditedOrderMap = new Map();
        this.editedQuoteItems.forEach(item => {
            if (item.order) {
                userEditedOrderMap.set(item.id, item.order);
            }
        });

        const buildQuoteItem = (item, editedItem, index, sourceItem, isOpportunityLineItem = false, isCloned = false) => {
            const isNonOliQuoteLineItem = item.IsNonOliQuoteLineItem || false;
            const pricebookEntryId = item.PricebookEntryId || (sourceItem?.Id && sourceItem.Id.startsWith('01u') ? sourceItem.Id : null);
            let salesPrice;
            if (editedItem && editedItem.salesPrice !== undefined) {
                salesPrice = parseFloat(editedItem.salesPrice);
                if (isNaN(salesPrice)) salesPrice = 0;
            } else if (isNonOliQuoteLineItem || isCloned) {
                salesPrice = item.UnitPrice != null ? item.UnitPrice : (item.ListPrice != null ? item.ListPrice : 0);
            } else {
                salesPrice = item.UnitPrice != null ? item.UnitPrice : (item.ListPrice != null ? item.ListPrice : 0);
            }
            const quantity = (isNonOliQuoteLineItem || isCloned) && !editedItem
                ? (item.Quantity != null ? item.Quantity : 1)
                : (editedItem ? editedItem.quantity : (item.Quantity != null ? item.Quantity : 1));
            const discount = (isNonOliQuoteLineItem || isCloned) && !editedItem
                ? (item.Discount != null ? item.Discount : null)
                : (editedItem ? editedItem.discount : item.Discount != null ? item.Discount : null);

            let listPrice = item.ListPrice != null ? item.ListPrice : 0;
            if (isCloned && editedItem) {
                const sourceProduct = this.allAvailableProducts.find(p => p.Product2Id === editedItem.Product2Id) ||
                    this.allQuoteLineItems.find(q => q.Product2Id === editedItem.Product2Id) ||
                    this.allActualQuoteLineItems.find(q => q.Product2Id === editedItem.Product2Id);
                if (sourceProduct && sourceProduct.ListPrice != null) {
                    listPrice = sourceProduct.ListPrice;
                }
            }
            if (!pricebookEntryId || !pricebookEntryId.startsWith('01u')) {
                console.warn(`Invalid PricebookEntryId for item ${item.Id || item.id}: ${pricebookEntryId}`);
                this.showNotification('Warning', `Invalid PricebookEntryId for product: ${item.ProductName || 'Unknown'}.`, 'warning');
            }
            const itemId = item.Id || editedItem?.id || item.id;
            const userEditedOrder = userEditedOrderMap.get(itemId);
            const itemOrder = userEditedOrder ||
                (editedItem ? editedItem.order : (item.SortOrder || index + 1));
            const savedQliId = item._matchedQliId   // OLI-backed: use matched QLI Id
                || (!item.IsOpportunityLineItem && !isCloned && item.Id && item.Id.length === 18 ? item.Id : null);
            const prodName = editedItem
                ? editedItem.productName
                : (item.Product_Name__c || item.ProductName || '');
            const isCustomizationProduct = prodName && (
                prodName.toLowerCase() === 'customization'
            );
            const disableClone = !this.isSystemAdmin && isCustomizationProduct;

            return {
                id: itemId,
                qliId: savedQliId || null, 
                oliId: item.IsOpportunityLineItem ? itemId : null, 
                IsOpportunityLineItem: item.IsOpportunityLineItem || false,
                productName: prodName,
                productDescription: editedItem ? editedItem.productDescription : item.ProductDescription || item.Product_Description__c || '',
                listPrice: listPrice,
                salesPrice: salesPrice,
                quantity: quantity,
                currency: this.quoteData.CurrencyIsoCode || 'USD',
                discount: discount != null ? discount.toString() : '-',
                discountDisplay: discount != null ? this.formatDiscountForDisplay(discount.toString()) : '-',
                discountAmount: this.calculateDiscountAmount(salesPrice, discount),
                discountAmountDisplay: '',
                actualprice: this.calculateActualPrice(salesPrice, discount),
                totalPrice: this.calculateTotalPrice(salesPrice, discount, quantity),
                Customization_Line_Item__c: item.Customization_Line_Item__c === true,
                Customization_line_item_price__c: item.Customization_line_item_price__c,
                Is_ASC_Line__c: item.Is_ASC_Line__c === true,
                Customization_Line_Item_Ref__c: item.Customization_Line_Item_Ref__c || null,
                isEditingProductName: false,
                isEditingProductDescription: false,
                isEditingSalesPrice: false,
                isEditingQuantity: false,
                isEditingDiscount: false,
                isEditingDiscountAmount: false,
                userEnteredDiscountAmount: null,
                isDropdownOpen: false,
                PricebookEntryId: pricebookEntryId,
                Product2Id: editedItem ? editedItem.Product2Id : item.Product2Id,
                order: itemOrder,
                isCloned: isCloned || (editedItem?.isCloned || false),
                disableClone: disableClone,
                initialValues: {
                    productName: prodName,
                    productDescription: editedItem ? editedItem.productDescription : item.ProductDescription || item.Product_Description__c || '',
                    salesPrice: salesPrice,
                    quantity: quantity,
                    discount: discount != null ? discount.toString() : '-',
                    order: itemOrder
                }
            };
        };

        const editedItemsMap = new Map(this.editedQuoteItems.map(item => [item.id, item]));
        let allItems = [];
        const oliMatchedQliIds = new Set(
            this.allQuoteLineItems
                .filter(i => i.IsOpportunityLineItem && i._matchedQliId)
                .map(i => i._matchedQliId)
        );
        const existingQuoteLineItems = this.allQuoteLineItems
            .filter(item =>
                !item.IsOpportunityLineItem &&
                !this.deselectedQuoteLineItemsSet.has(item.Id) &&
                !(this.deletedClonedItems && this.deletedClonedItems.has(item.Id)) &&
                !oliMatchedQliIds.has(item.Id)  
            )
            .map((item, index) => {
                const editedItem = editedItemsMap.get(item.Id);
                const isCloned = item.Is_Cloned__c || false;
                return buildQuoteItem(item, editedItem, index, item, false, isCloned);
            });
        const newAvailableProducts = Array.from(this.selectedAvailableProductsSet)
            .map(id => this.allAvailableProducts.find(product => product.Id === id))
            .filter(product => product && !this.deselectedQuoteLineItemsSet.has(product.Id) && !product.Is_Cloned__c && !(this.deletedClonedItems && this.deletedClonedItems.has(product.Id)))
            .map((product, index) => {
                const editedItem = editedItemsMap.get(product.Id);
                return buildQuoteItem(product, editedItem, existingQuoteLineItems.length + index, product, false, false);
            });

        const opportunityLineItems = this.allQuoteLineItems
            .filter(item => item.IsOpportunityLineItem
                && !this.deselectedQuoteLineItemsSet.has(item.Id)
                && !(this.deletedClonedItems && this.deletedClonedItems.has(item.Id))
                && this.selectedQuoteLineItemsSet.has(item.Id)) 
            .map((item, index) => {
                const editedItem = editedItemsMap.get(item.Id);
                return buildQuoteItem(item, editedItem, existingQuoteLineItems.length + newAvailableProducts.length + index, item, true, false);
            });
        const clonedItems = this.editedQuoteItems
            .filter(item => item.id.startsWith('CLONE_') && !this.deselectedQuoteLineItemsSet.has(item.id) && !(this.deletedClonedItems && this.deletedClonedItems.has(item.id)))
            .map((item, index) => {
                const sourceItem = this.allAvailableProducts.find(p => p.Product2Id === item.Product2Id) ||
                    this.allQuoteLineItems.find(q => q.Id === item.id) ||
                    this.allActualQuoteLineItems.find(q => q.Product2Id === item.Product2Id);
                return buildQuoteItem(item, item, existingQuoteLineItems.length + newAvailableProducts.length + opportunityLineItems.length + index, sourceItem, false, true);
            });
        allItems = [
            ...existingQuoteLineItems,
            ...newAvailableProducts,
            ...opportunityLineItems,
            ...clonedItems
        ];
        const uniqueItems = [];
        const seenNonOliProduct2Ids = new Set();
        const seenCustomizationIds = new Set();
        allItems.sort((a, b) => a.order - b.order);
        allItems.forEach(item => {
            if (item.isCloned) {
                uniqueItems.push(item);
            } else if (item.IsOpportunityLineItem) {
                uniqueItems.push(item);
            }else if (item.Customization_Line_Item__c === true) {
                // Customization items (CQLs + ASC) share Product2Id legitimately
                // (all CQLs use the single "Customization" product), but each row
                // is a unique QLI record. Dedupe by Id, not by Product2Id.
                if (!seenCustomizationIds.has(item.id)) {
                    uniqueItems.push(item);
                    seenCustomizationIds.add(item.id);
                }
            }  else if (!seenNonOliProduct2Ids.has(item.Product2Id)) {
                uniqueItems.push(item);
                seenNonOliProduct2Ids.add(item.Product2Id);
            }
        });
        uniqueItems.forEach((item, index) => {
            item.order = index + 1;
            item.initialValues.order = index + 1;
        });
        this.quoteItems = uniqueItems;
        this.editedQuoteItems = uniqueItems.map(item => ({
            id: item.id,
            productName: item.productName,
            productDescription: item.productDescription,
            salesPrice: item.salesPrice,
            quantity: item.quantity,
            discount: item.discount,
            order: item.order,
            Product2Id: item.Product2Id,
            PricebookEntryId: item.PricebookEntryId,
            sortOrder: item.sortOrder,
            isCloned: item.isCloned
        }));
        this.noData = uniqueItems.length === 0;
        this.calculateTotalQuotePrice();
        //this.isLoading = false;
        this.savedStep3State = null;
        this.loadInitialActualQuoteLineItems();
    }
    formatDiscountForDisplay(discountStr) {
        if (!discountStr || discountStr === '-') return '-';
        const num = parseFloat(discountStr);
        if (isNaN(num)) return '-';
        return Math.trunc(num * 100) / 100 + '';
    }

    async loadInitialActualQuoteLineItems() {
        try {
            this.isLoading = true;
            const result = await getQuoteLineItems({ quoteId: this.quoteId });
            this.allActualQuoteLineItems = this.transformQuoteLineItemData(result);
        } catch (error) {
            console.error('Error loading actual Quote Line Items:', error);
        } finally {
            this.isLoading = false;
        }
    }

    moveUp(event) {
        const itemId = event.target.dataset.id;
        const index = this.quoteItems.findIndex(item => item.id === itemId);
        if (index <= 0) return;
        this.isLoading = true;
        const updatedItems = [...this.quoteItems];
        const temp = updatedItems[index];
        updatedItems[index] = updatedItems[index - 1];
        updatedItems[index - 1] = temp;
        updatedItems[index].order = index + 1;
        updatedItems[index - 1].order = index;
        this.quoteItems = updatedItems;
        this.editedQuoteItems = this.quoteItems.map(item => ({
            id: item.id,
            productName: item.productName,
            productDescription: item.productDescription,
            salesPrice: item.salesPrice,
            quantity: item.quantity,
            discount: item.discount,
            order: item.order,
            Product2Id: item.Product2Id,
            PricebookEntryId: item.PricebookEntryId,
            isCloned: item.isCloned || false
        }));
        this.isLoading = false;
    }

    moveDown(event) {
        const itemId = event.target.dataset.id;
        const index = this.quoteItems.findIndex(item => item.id === itemId);
        if (index >= this.quoteItems.length - 1) return;
        this.isLoading = true;
        const updatedItems = [...this.quoteItems];
        const temp = updatedItems[index];
        updatedItems[index] = updatedItems[index + 1];
        updatedItems[index + 1] = temp;
        updatedItems[index].order = index + 1;
        updatedItems[index + 1].order = index + 2;
        this.quoteItems = updatedItems;
        this.editedQuoteItems = this.quoteItems.map(item => ({
            id: item.id,
            productName: item.productName,
            productDescription: item.productDescription,
            salesPrice: item.salesPrice,
            quantity: item.quantity,
            discount: item.discount,
            order: item.order,
            Product2Id: item.Product2Id,
            PricebookEntryId: item.PricebookEntryId,
            isCloned: item.isCloned || false
        }));
        this.isLoading = false;
    }

    handleInputChange(event) {
        const field = event.target.dataset.field;
        const id = event.target.dataset.id;
        let value = event.target.value;
        if (field === 'quantity') {
            if (value === '') {
                value = '';
            } else {
                const parsedValue = parseInt(value, 10);
                if (isNaN(parsedValue) || !/^\d+$/.test(value)) {
                    this.showNotification('Error', 'Quantity must be a valid positive integer.', 'error');
                    value = this.quoteItems.find(item => item.id === id)?.quantity || '1';
                } else if (parsedValue <= 0) {
                    this.showNotification('Warning', 'Quantity must be at least 1.', 'warning');
                    value = '1';
                } else {
                    value = parsedValue.toString();
                }
            }
        } else if (field === 'salesPrice') {
            if (value === '') {
                value = '';
            } else {
                let validValue = value.match(/^-?\d+(\.\d{0,2})?$/);
                if (!validValue) {
                    this.showNotification('Error', 'Invalid sales price. Please enter a valid number.', 'error');
                    return;
                }
                const numericValue = parseFloat(validValue[0]);
                if (numericValue < 0) {
                    const currentItem = this.quoteItems.find(item => item.id === id);
                    if (!currentItem || !this.isLumpsumDiscountProduct(currentItem.productName)) {
                        this.showNotification(
                            'Error',
                            'Negative sales price is only allowed for Lumpsum Discount Products.',
                            'error'
                        );
                        const previousValue = currentItem?.salesPrice || '0';
                        value = previousValue.toString();

                        setTimeout(() => {
                            const inputElement = this.template.querySelector(
                                `lightning-input[data-id="${id}"][data-field="salesPrice"]`
                            );
                            if (inputElement) {
                                inputElement.value = previousValue;
                            }
                        }, 0);
                        return;
                    }
                }
                value = validValue[0];
            }
        } else if (field === 'discount') {
            if (value === '' || value === '-') {
                value = '-';
            } else {
                let validValue = value.match(/^-?\d+(\.\d{0,2})?$/);
                if (!validValue) {
                    this.showNotification('Error', 'Invalid discount. Please enter a valid number.', 'error');
                    return;
                }
                value = validValue[0];
                if (parseFloat(value) < 0 || parseFloat(value) > 100) {
                    this.showNotification('Error', 'Discount must be between 0 and 100.', 'error');
                    return;
                }
            }
        }
        const quoteItemIndex = this.quoteItems.findIndex(item => item.id === id);
        if (quoteItemIndex !== -1) {
            const updatedItem = { ...this.quoteItems[quoteItemIndex], [field]: value };
            if (field === 'discount') {
                updatedItem.discountDisplay = value === '-' ? '-' : this.formatDiscountForDisplay(value);
            }
            if (field === 'salesPrice' || field === 'discount' || field === 'quantity') {
                if (field !== 'quantity') {
                    if (field === 'salesPrice') {
                        const existingDiscountAmount = parseFloat(updatedItem.discountAmount);
                        if (!isNaN(existingDiscountAmount) && existingDiscountAmount > 0) {
                            const newPct = this.calculateDiscountPercentage(
                                updatedItem.salesPrice,
                                existingDiscountAmount
                            );
                            updatedItem.discount = newPct ? newPct.toString() : '-';
                            updatedItem.discountDisplay = newPct
                                ? this.formatDiscountForDisplay(newPct.toString())
                                : '-';
                        } else {
                            updatedItem.discountAmount = this.calculateDiscountAmount(
                                updatedItem.salesPrice,
                                updatedItem.discount === '-' ? null : updatedItem.discount
                            );
                        }
                    } else if (field === 'discount') {
                        updatedItem.userEnteredDiscountAmount = null;
                        updatedItem.discountAmount = this.calculateDiscountAmount(
                            updatedItem.salesPrice,
                            updatedItem.discount === '-' ? null : updatedItem.discount
                        );
                    }
                    updatedItem.actualprice = this.calculateActualPrice(
                        updatedItem.salesPrice,
                        updatedItem.discount === '-' ? null : updatedItem.discount
                    );
                }
                updatedItem.totalPrice = this.calculateTotalPrice(
                    updatedItem.salesPrice,
                    updatedItem.discount === '-' ? null : updatedItem.discount,
                    updatedItem.quantity
                );
            }

            if (field === 'discountAmount') {
                updatedItem.userEnteredDiscountAmount = value === '' ? null : value;
                updatedItem.discountAmount = value || 0;
                updatedItem.discountAmountDisplay = value;
                const calculatedPercentage = this.calculateDiscountPercentage(
                    updatedItem.salesPrice,
                    updatedItem.discountAmount
                );
                updatedItem.discount = calculatedPercentage ? calculatedPercentage.toString() : '-';
                updatedItem.discountDisplay = calculatedPercentage
                    ? this.formatDiscountForDisplay(calculatedPercentage)
                    : '-';
                updatedItem.actualprice = this.calculateActualPrice(
                    updatedItem.salesPrice,
                    updatedItem.discount === '-' ? null : updatedItem.discount
                );
                updatedItem.totalPrice = this.calculateTotalPrice(
                    updatedItem.salesPrice,
                    updatedItem.discount === '-' ? null : updatedItem.discount,
                    updatedItem.quantity
                );
            }
            this.quoteItems = [
                ...this.quoteItems.slice(0, quoteItemIndex),
                updatedItem,
                ...this.quoteItems.slice(quoteItemIndex + 1)
            ];
            const editedItemIndex = this.editedQuoteItems.findIndex(item => item.id === id);
            const updatedEditedItem = {
                id,
                productName: updatedItem.productName,
                productDescription: updatedItem.productDescription,
                salesPrice: updatedItem.salesPrice,
                quantity: updatedItem.quantity,
                discount: updatedItem.discount,
                discountAmount: updatedItem.discountAmount,
                userEnteredDiscountAmount: updatedItem.userEnteredDiscountAmount || null,
                order: updatedItem.order,
                Product2Id: updatedItem.Product2Id,
                PricebookEntryId: updatedItem.PricebookEntryId,
                isCloned: updatedItem.isCloned || false
            };
            if (editedItemIndex !== -1) {
                this.editedQuoteItems = [
                    ...this.editedQuoteItems.slice(0, editedItemIndex),
                    updatedEditedItem,
                    ...this.editedQuoteItems.slice(editedItemIndex + 1)
                ];
            } else {
                this.editedQuoteItems = [...this.editedQuoteItems, updatedEditedItem];
            }
            this.calculateTotalQuotePrice();
            // NEW — if a CQL's Proposed Price changed, recalc the ASC line
            if (field === 'salesPrice' && updatedItem.Customization_Line_Item__c === true &&  updatedItem.Is_ASC_Line__c !== true) {
                this.recalculateAscPrice();
            }
            if (field === 'quantity' && value !== event.target.value) {
                setTimeout(() => {
                    const inputElement = this.template.querySelector(`lightning-input[data-id="${id}"][data-field="${field}"]`);
                    if (inputElement) {
                        inputElement.value = value;
                    }
                }, 0);
            }
        }
    }

    toggleEditMode(event) {
        const field = event.target.dataset.field;
        const id = event.target.dataset.id;
        const quoteItemIndex = this.quoteItems.findIndex(item => item.id === id);

        if (!this.isSystemAdmin) {
            if (field === 'productName' || field === 'productDescription') {
                return;
            }
        }
        if (quoteItemIndex !== -1) {
            if (!this.quoteItems[quoteItemIndex][`isEditing${field.charAt(0).toUpperCase() + field.slice(1)}`]) {
                const currentItem = this.quoteItems[quoteItemIndex];
                let discountAmountDisplay = '';
                if (field === 'discountAmount') {
                    discountAmountDisplay = currentItem.discountAmount > 0 ? currentItem.discountAmount : '';
                }
                this.quoteItems[quoteItemIndex] = {
                    ...currentItem,
                    discount: currentItem.discount === '' ? '-' : currentItem.discount,
                    quantity: currentItem.quantity === '' ? '0' : currentItem.quantity,
                    salesPrice: currentItem.salesPrice === '' ? '0' : currentItem.salesPrice,
                    discountAmountDisplay: field === 'discountAmount' ? discountAmountDisplay : currentItem.discountAmountDisplay,
                    discountDisplay: field === 'discount'
                        ? this.formatDiscountForDisplay(currentItem.discount)
                        : currentItem.discountDisplay,
                    [`isEditing${field.charAt(0).toUpperCase() + field.slice(1)}`]: true
                };
                this.quoteItems = [...this.quoteItems];
                setTimeout(() => {
                    const inputElement = this.template.querySelector(`lightning-input[data-id="${id}"][data-field="${field}"], lightning-textarea[data-id="${id}"][data-field="${field}"]`);
                    if (inputElement) {
                        inputElement.focus();
                    }
                }, 0);
            }
        }
    }

    handleInputBlur(event) {
        const field = event.target.dataset.field;
        const id = event.target.dataset.id;
        const quoteItemIndex = this.quoteItems.findIndex(item => item.id === id);

        if (quoteItemIndex !== -1) {
            let updatedItem = { ...this.quoteItems[quoteItemIndex] };
            if (field === 'quantity') {
                let value = event.target.value.trim();
                if (value === '' || parseInt(value, 10) === 0) {
                    updatedItem.quantity = '1';
                    this.showNotification('Info', 'Quantity set to 1.', 'info');
                }
            } else if (field === 'salesPrice') {
                let value = event.target.value.trim();
                if (value === '' || value === '-') {
                    updatedItem.salesPrice = '0';
                } else {
                    const num = parseFloat(value);
                    if (!isNaN(num)) {
                        if (num < 0 && !this.isLumpsumDiscountProduct(updatedItem.productName)) {
                            this.showNotification(
                                'Warning',
                                'Negative sales price reverted. Only Lumpsum Discount Products can have negative prices.',
                                'warning'
                            );
                            updatedItem.salesPrice = updatedItem.initialValues?.salesPrice?.toString() || '0';
                        } else {
                            updatedItem.salesPrice = num.toString();
                        }
                    } else {
                        updatedItem.salesPrice = '0';
                    }
                }
            }
            updatedItem[`isEditing${field.charAt(0).toUpperCase() + field.slice(1)}`] = false;
            this.quoteItems[quoteItemIndex] = updatedItem;
            this.quoteItems = [...this.quoteItems];
        }
    }

    handleClone(event) {
        this.isLoading = true;
        const itemId = event.target.dataset.id;
        if (!itemId) {
            this.isLoading = false;
            this.showNotification('Error', 'Couldn\'t find that item, Please check and try again.', 'error');
            return;
        }
        setTimeout(() => {
            const itemIndex = this.quoteItems.findIndex(item => item.id === itemId);
            if (itemIndex === -1) {
                console.error('Quote line item not found:', itemId);
                this.isLoading = false;
                this.showNotification('Error', 'Quote line item not found.', 'error');
                return;
            }
            // Block cloning of QLIs that originated from a Customization Line Item.
            // These rows (CQLs + the ASC summary line) are managed by the
            // customization flow and recalculated automatically — cloning them
            // would create duplicate converted records and corrupt the ASC math.
            const targetItem = this.quoteItems.find(item => item.id === itemId);
            if (targetItem && targetItem.Customization_Line_Item__c === true) {
                this.isLoading = false;
                this.closeAllDropdowns();
                this.showNotification(
                    'Action Not Allowed',
                    'Quote line items created from a Customization Line Item cannot be cloned.',
                    'warning'
                );
                return;
            }
            const originalItem = this.quoteItems[itemIndex];
            const newId = this.generateUniqueId();
            const clonedItem = {
                ...originalItem,
                id: newId,
                qliId: null,      
                oliId: null,     
                userEnteredDiscountAmount: null,
                isEditingProductName: false,
                isEditingProductDescription: false,
                isEditingSalesPrice: false,
                isEditingQuantity: false,
                isEditingDiscount: false,
                isDropdownOpen: false,
                order: itemIndex + 2,
                isCloned: true,
                initialValues: {
                    productName: originalItem.productName,
                    productDescription: originalItem.productDescription,
                    salesPrice: originalItem.salesPrice,
                    quantity: originalItem.quantity,
                    discount: originalItem.discount,
                    discountDisplay: originalItem.discountDisplay,
                    order: itemIndex + 2
                }
            };
            const updatedQuoteItems = [...this.quoteItems];
            updatedQuoteItems.splice(itemIndex + 1, 0, clonedItem);
            for (let i = itemIndex + 2; i < updatedQuoteItems.length; i++) {
                updatedQuoteItems[i] = {
                    ...updatedQuoteItems[i],
                    order: i + 1,
                    initialValues: {
                        ...updatedQuoteItems[i].initialValues,
                        order: i + 1
                    }
                };
            }
            this.quoteItems = updatedQuoteItems;
            this.editedQuoteItems = [
                ...this.editedQuoteItems,
                {
                    id: newId,
                    productName: clonedItem.productName,
                    productDescription: clonedItem.productDescription,
                    salesPrice: clonedItem.salesPrice,
                    quantity: clonedItem.quantity,
                    discount: clonedItem.discount,
                    order: clonedItem.order,
                    Product2Id: clonedItem.Product2Id,
                    PricebookEntryId: clonedItem.PricebookEntryId,
                    isCloned: true
                }
            ];
            this.noData = false;
            this.closeAllDropdowns();
            this.calculateTotalQuotePrice();
            this.isLoading = false;
            this.showNotification('Success', 'Quote line item cloned successfully.', 'success');
        }, 50);
    }

    async handleDelete(event) {
        this.isLoading = true;
        const itemId = event.target.dataset.id;
        const itemIndex = this.quoteItems.findIndex(item => item.id === itemId);
        if (itemIndex === -1) {
            this.isLoading = false;
            this.showNotification('Error', 'Quote line item not found.', 'error');
            return;
        }
        const deletedItem = this.quoteItems[itemIndex];
        const deletedProduct2Id = deletedItem.Product2Id;
        const hasOtherItemWithSameProduct = this.quoteItems.some(
            (item, idx) => idx !== itemIndex && item.Product2Id === deletedProduct2Id
        );

        if (!hasOtherItemWithSameProduct) {
            this.deselectedQuoteLineItemsSet.add(itemId);
            this.selectedQuoteLineItemsSet.delete(itemId);
            this.selectedAvailableProductsSet.delete(itemId);
            if (deletedItem.oliId && deletedItem.oliId !== itemId) {
                this.deselectedQuoteLineItemsSet.add(deletedItem.oliId);
                this.selectedQuoteLineItemsSet.delete(deletedItem.oliId);
            }
            if (deletedItem.qliId) {
                this.deselectedQuoteLineItemsSet.add(deletedItem.qliId);
                const matchedOliId = this._qliIdToOliIdMap?.get(deletedItem.qliId);
                if (matchedOliId) {
                    this.deselectedQuoteLineItemsSet.add(matchedOliId);
                    this.selectedQuoteLineItemsSet.delete(matchedOliId);
                }
            }
        } else {
            if (!this.deletedClonedItems) this.deletedClonedItems = new Set();
            this.deletedClonedItems.add(itemId);
            if (deletedItem.qliId) {
                this.deletedClonedItems.add(deletedItem.qliId);
            }
            const oliToUncheck = deletedItem.oliId || itemId;
            this.deselectedQuoteLineItemsSet.add(oliToUncheck);
            this.selectedQuoteLineItemsSet.delete(oliToUncheck);
            if (deletedItem.qliId) {
                this.deselectedQuoteLineItemsSet.add(deletedItem.qliId);
            }
        }
        this.quoteItems.splice(itemIndex, 1);
        this.quoteItems = this.quoteItems.map((item, idx) => ({
            ...item,
            order: idx + 1
        }));
        this.editedQuoteItems = this.quoteItems.map(item => ({
            id: item.id,
            productName: item.productName,
            productDescription: item.productDescription,
            salesPrice: item.salesPrice,
            quantity: item.quantity,
            discount: item.discount,
            order: item.order,
            Product2Id: item.Product2Id,
            PricebookEntryId: item.PricebookEntryId,
            isCloned: item.isCloned || false
        }));
        if (this.quoteItems.length === 0) {
            this.noData = true;
        }

        this.selectedQuoteLineItems = Array.from(this.selectedQuoteLineItemsSet);
        this.selectedAvailableProducts = Array.from(this.selectedAvailableProductsSet);
        this.closeAllDropdowns();
        this.calculateTotalQuotePrice();
        // NEW — if a CQL was deleted, recalc the ASC line
        if (deletedItem.Customization_Line_Item__c === true && deletedItem.Is_ASC_Line__c !== true) {
            this.recalculateAscPrice();
        }
        this.isLoading = false;
        this.showNotification('Success', 'Quote line item deleted successfully.', 'success');
    }

    generateUniqueId() {
        return 'CLONE_' + Date.now() + '_' + Math.random().toString(36).substr(2, 9);
    }

    calculateActualPrice(salesPrice, discount) {
        const parsedSalesPrice = parseFloat(salesPrice);
        const parsedDiscount = discount === '-' || discount == null ? null : parseFloat(discount);
        if (!parsedSalesPrice || isNaN(parsedSalesPrice)) return 0.00;
        if (!parsedDiscount) return parsedSalesPrice.toFixed(2);
        return (parsedSalesPrice - (parsedSalesPrice * (parsedDiscount / 100))).toFixed(2);
    }

    calculateDiscountAmount(salesPrice, discount) {
        const parsedSalesPrice = parseFloat(salesPrice);
        const parsedDiscount = discount === '-' || discount == null ? null : parseFloat(discount);
        if (!parsedSalesPrice || isNaN(parsedSalesPrice) || !parsedDiscount) return 0.00;
        return (parsedSalesPrice * (parsedDiscount / 100)).toFixed(2);
    }

    calculateDiscountPercentage(salesPrice, discountAmount) {
        const parsedSalesPrice = parseFloat(salesPrice);
        const parsedDiscountAmount = parseFloat(discountAmount);
        if (!parsedSalesPrice || isNaN(parsedSalesPrice) || parsedSalesPrice === 0) return null;
        if (!parsedDiscountAmount || isNaN(parsedDiscountAmount) || parsedDiscountAmount === 0) return null;
        const percentage = (parsedDiscountAmount / parsedSalesPrice) * 100;
        return percentage.toString();
    }

    calculateTotalPrice(salesPrice, discount, quantity) {
        const parsedSalesPrice = parseFloat(salesPrice);
        const parsedDiscount = discount === '-' || discount == null ? null : parseFloat(discount);
        const parsedQuantity = parseFloat(quantity) || 0;
        if (!parsedSalesPrice || isNaN(parsedSalesPrice) || !parsedQuantity) return 0.00;
        if (parsedDiscount) {
            return ((parsedSalesPrice - (parsedSalesPrice * (parsedDiscount / 100))) * parsedQuantity).toFixed(2);
        }
        return (parsedSalesPrice * parsedQuantity).toFixed(2);
    }

    isLumpsumDiscountProduct(productName) {
        if (!productName) return false;
        const name = productName.toLowerCase().trim();
        const lumpsumPatterns = [
            'Lumpsum Discount',
            'lumpsum discount',
            'lump sum discount',
            'lump-sum discount',
            'lumsum discount',
            'discount lumpsum',
            'discount lump sum',
            'discount - lumpsum',
            'discount-lumpsum'
        ];
        return lumpsumPatterns.some(pattern => name.includes(pattern));
    }

    showNotification(title, message, variant) {
        const evt = new ShowToastEvent({
            title: title,
            message: message,
            variant: variant
        });
        this.dispatchEvent(evt);
    }

    toggleDropdown(event) {
        event.stopPropagation();
        const itemId = event.target.dataset.id;
        const itemIndex = this.quoteItems.findIndex(item => item.id === itemId);
        this.quoteItems.forEach(ele => {
            ele.isDropdownOpen = false;
        });
        if (itemIndex !== -1) {
            this.quoteItems[itemIndex].isDropdownOpen = !this.quoteItems[itemIndex].isDropdownOpen;
        }
    }

    closeDropdowns(event) {
        const dropdowns = this.template.querySelectorAll('.slds-dropdown_right');
        dropdowns.forEach(ele => {
            if (!ele.contains(event.target)) {
                this.closeAllDropdowns();
            }
        });
    }

    closeAllDropdowns() {
        this.quoteItems = this.quoteItems.map(qli => {
            return { ...qli, isDropdownOpen: false };
        });
    }

    async loadInitialQuoteLineItems() {
        if (!this.quoteId || !this.quoteData.OpportunityId) {
            console.warn('No quoteId or OpportunityId available for fetching line items');
            this.showToast('Warning', 'Quote ID or Opportunity ID is missing. Cannot load line items.', 'warning');
            this.quoteLineItems = [];
            this.allQuoteLineItems = [];
            this.isLoading = false;
            return;
        }
        this.isLoading = true;
        try {
            const [quoteLineItems, oppLineItems] = await Promise.all([
                getQuoteLineItems({ quoteId: this.quoteId }),
                getAllOpportunityLineItems({ opportunityId: this.quoteData.OpportunityId })
            ]);
            const allQLIs = quoteLineItems; 
            const originalQuoteLineItems = quoteLineItems.filter(item => !item.Is_Cloned__c);
            const clonedQuoteLineItems = quoteLineItems.filter(item => item.Is_Cloned__c);
            const previousDeletedClonedItems = new Set(this.deletedClonedItems || []);
            this.deletedClonedItems = new Set(previousDeletedClonedItems);
            const oliIdToQliMap = new Map();  
            const qliIdToOliIdMap = new Map();
            const anyHasOliField = allQLIs.some(q => q.OpportunityLineItemId);
            if (anyHasOliField) {
                const oliFieldMap = new Map(); 
                allQLIs.forEach(qli => {
                    if (qli.OpportunityLineItemId) {
                        if (!oliFieldMap.has(qli.OpportunityLineItemId)) {
                            oliFieldMap.set(qli.OpportunityLineItemId, []);
                        }
                        oliFieldMap.get(qli.OpportunityLineItemId).push(qli);
                    }
                });

                oppLineItems.forEach(oli => {
                    const matchedQlis = oliFieldMap.get(oli.Id) || [];
                    matchedQlis.sort((a, b) => (a.SortOrder || 9999) - (b.SortOrder || 9999));
                    const matchedQli = matchedQlis[0] || null;
                    oliIdToQliMap.set(oli.Id, matchedQli);
                    if (matchedQli) {
                        qliIdToOliIdMap.set(matchedQli.Id, oli.Id);
                    }
                });
                const unmatchedOlis = oppLineItems.filter(oli => !oliIdToQliMap.get(oli.Id));
                const unmatchedQlis = allQLIs.filter(q => !q.OpportunityLineItemId);
                if (unmatchedOlis.length > 0 && unmatchedQlis.length > 0) {
                    const unmatchedOlisByProduct = new Map();
                    unmatchedOlis.forEach(oli => {
                        if (!unmatchedOlisByProduct.has(oli.Product2Id)) unmatchedOlisByProduct.set(oli.Product2Id, []);
                        unmatchedOlisByProduct.get(oli.Product2Id).push(oli);
                    });
                    const unmatchedQlisByProduct = new Map();
                    unmatchedQlis.forEach(qli => {
                        if (!unmatchedQlisByProduct.has(qli.Product2Id)) unmatchedQlisByProduct.set(qli.Product2Id, []);
                        unmatchedQlisByProduct.get(qli.Product2Id).push(qli);
                    });
                    unmatchedQlisByProduct.forEach(group => group.sort((a, b) => (a.SortOrder || 9999) - (b.SortOrder || 9999)));
                    unmatchedOlisByProduct.forEach((oliGroup, product2Id) => {
                        const qliGroup = unmatchedQlisByProduct.get(product2Id) || [];
                        oliGroup.sort((a, b) => a.Id < b.Id ? -1 : a.Id > b.Id ? 1 : 0);
                        oliGroup.forEach((oli, idx) => {
                            const matchedQli = qliGroup[idx] || null;
                            oliIdToQliMap.set(oli.Id, matchedQli);
                            if (matchedQli) qliIdToOliIdMap.set(matchedQli.Id, oli.Id);
                        });
                    });
                }
            } else {
                const olisByProduct2Id = new Map();
                oppLineItems.forEach(oli => {
                    if (!olisByProduct2Id.has(oli.Product2Id)) olisByProduct2Id.set(oli.Product2Id, []);
                    olisByProduct2Id.get(oli.Product2Id).push(oli);
                });
                const allQlisByProduct2Id = new Map();
                allQLIs.forEach(qli => {
                    if (!allQlisByProduct2Id.has(qli.Product2Id)) allQlisByProduct2Id.set(qli.Product2Id, []);
                    allQlisByProduct2Id.get(qli.Product2Id).push(qli);
                });
                allQlisByProduct2Id.forEach(group =>
                    group.sort((a, b) => (a.SortOrder || 9999) - (b.SortOrder || 9999))
                );

                olisByProduct2Id.forEach((oliGroup, product2Id) => {
                    const qliGroup = allQlisByProduct2Id.get(product2Id) || [];
                    oliGroup.sort((a, b) => a.Id < b.Id ? -1 : a.Id > b.Id ? 1 : 0);
                    oliGroup.forEach((oli, idx) => {
                        const matchedQli = qliGroup[idx] || null;
                        oliIdToQliMap.set(oli.Id, matchedQli);
                        if (matchedQli) qliIdToOliIdMap.set(matchedQli.Id, oli.Id);
                    });
                });
            }
            this._qliIdToOliIdMap = qliIdToOliIdMap;
            const oppLineItemsWithQuoteChanges = oppLineItems.map(oli => {
                const matchedQli = oliIdToQliMap.get(oli.Id);
                const oliCopy = { ...oli };

                if (matchedQli) {
                    if (matchedQli.Quantity != null) oliCopy.Quantity = matchedQli.Quantity;
                    if (matchedQli.UnitPrice != null) oliCopy.UnitPrice = matchedQli.UnitPrice;
                    if (matchedQli.Discount != null) oliCopy.Discount = matchedQli.Discount;
                    oliCopy.Product_Name__c = matchedQli.Product_Name__c || oliCopy.Product_Name__c;
                    oliCopy.Product_Description__c = matchedQli.Product_Description__c || oliCopy.Product_Description__c;
                    oliCopy.HasQuoteLineItemData = true;
                    oliCopy._matchedQliId = matchedQli.Id;
                    oliCopy._matchedQliIsClone = matchedQli.Is_Cloned__c || false;
                    oliCopy.Customization_Line_Item__c = matchedQli.Customization_Line_Item__c || false;
                    oliCopy.Customization_line_item_price__c = matchedQli.Customization_line_item_price__c != null
                        ? matchedQli.Customization_line_item_price__c
                        : null;
                }
                return oliCopy;
            });
            const processedOppLineItems = this.transformLineItemData(oppLineItems, true).map(item => ({
                ...item,
                IsOpportunityLineItem: true
            }));
            const transformedOppLineItems = this.transformLineItemData(oppLineItemsWithQuoteChanges, false).map((item, idx) => {
                const originalOli = oppLineItemsWithQuoteChanges[idx];
                const matchedQliId = originalOli?._matchedQliId || null;
                const matchedQliIsClone = originalOli?._matchedQliIsClone || false;
                const matchedQli = matchedQliId ? allQLIs.find(q => q.Id === matchedQliId) : null;
                return {
                    ...item,
                    _matchedQliId: matchedQliId,
                    _matchedQliIsClone: matchedQliIsClone,
                    SortOrder: matchedQli?.SortOrder || item.SortOrder,
                    IsOpportunityLineItem: true,
                    HasQuoteLineItemData: !!matchedQli
                };
            });
            const matchedQliIds = new Set(
                Array.from(oliIdToQliMap.values())
                    .filter(Boolean)
                    .map(q => q.Id)
            );
            const orphanClonedQLIs = clonedQuoteLineItems.filter(q => !matchedQliIds.has(q.Id));
            const transformedOrphanClones = this.transformLineItemData(orphanClonedQLIs, false).map(item => ({
                ...item,
                IsOpportunityLineItem: false,
                IsNonOliQuoteLineItem: true,
                Is_Cloned__c: true,
                HasQuoteLineItemData: true
            }));
            const nonOliNonClonedItems = originalQuoteLineItems.filter(
                item => !processedOppLineItems.some(oli => oli.Product2Id === item.Product2Id)
            );
            const transformedNonOliItems = this.transformLineItemData(nonOliNonClonedItems, false).map(item => ({
                ...item,
                IsOpportunityLineItem: false,
                IsNonOliQuoteLineItem: true,
                HasQuoteLineItemData: true
            }));
            // Filter restricted products from the Opportunity Products section for non-admins.
            // Backed OLIs/QLIs that already exist in allQuoteLineItems are unaffected — they
            // continue to load and render in Step 3 normally.
            const visibleOppLineItems = this.isSystemAdmin
                ? processedOppLineItems
                : processedOppLineItems.filter(item => !this.restrictedProductNames.includes(item.ProductName));
            this.quoteLineItems = visibleOppLineItems;
            this.filteredQuoteLineItems = visibleOppLineItems;
            this.allQuoteLineItems = [
                ...transformedOppLineItems,
                ...transformedOrphanClones,
                ...transformedNonOliItems
            ];

            this.quoteLineItemIds = new Set(processedOppLineItems.map(item => item.Product2Id));

            const previousDeselected = new Set(this.deselectedQuoteLineItemsSet);
            this.selectedQuoteLineItemsSet = new Set(
                processedOppLineItems
                    .filter(item => {
                        const hasMatch = !!oliIdToQliMap.get(item.Id);
                        return hasMatch && !previousDeselected.has(item.Id);
                    })
                    .map(item => item.Id)
            );
            this.deselectedQuoteLineItemsSet = new Set([
                ...previousDeselected,
                ...processedOppLineItems
                    .filter(item => !oliIdToQliMap.get(item.Id))
                    .map(item => item.Id)
            ]);
            const nonOliAndOrphanItems = [...transformedNonOliItems, ...transformedOrphanClones];
            this.selectedAvailableProductsSet = new Set([
                ...this.selectedAvailableProductsSet,
                ...nonOliAndOrphanItems
                    .filter(item => !previousDeselected.has(item.Id))
                    .map(item => item.Id)
            ]);
            transformedOrphanClones.forEach(item => {
                this.deselectedQuoteLineItemsSet.delete(item.Id);
                this.selectedAvailableProductsSet.add(item.Id);
            });

            this.selectedQuoteLineItems = Array.from(this.selectedQuoteLineItemsSet);
            this.selectedAvailableProducts = Array.from(this.selectedAvailableProductsSet);
            this.hasLoadedAllQuoteLineItems = true;
            this.enableQuoteLineItemLoadMore = processedOppLineItems.length >= this.quoteLineItemRowLimit;

        } catch (error) {
            console.error('Error loading line items:', error);
            this.showToast('Error', 'Error loading Quote and Opportunity Line Items: ' + this.reduceErrors(error), 'error');
            this.quoteLineItems = [];
            this.allQuoteLineItems = [];
        } finally {
            this.isLoading = false;
        }
    }

    loadMoreQuoteLineItemData(event) {
        if (this.isSearching) return;
        const target = event.target;
        target.isLoading = true;
        this.quoteLineItemRowOffSet += this.quoteLineItemRowLimit;
        Promise.all([
            getQuoteLineItems({ quoteId: this.quoteId }),
            getAllOpportunityLineItems({ opportunityId: this.quoteData.OpportunityId })
        ])
            .then(([quoteLineItems, oppLineItems]) => {
                const quoteProductIds = new Set(quoteLineItems.map(item => item.Product2Id));
                const transformedQuoteLineItems = this.transformLineItemData(quoteLineItems, false)
                    .map(item => ({ ...item, IsOpportunityLineItem: false }))
                    .slice(this.quoteLineItemRowOffSet, this.quoteLineItemRowOffSet + this.quoteLineItemRowLimit);
                const uniqueOppLineItems = oppLineItems.filter(item => !quoteProductIds.has(item.Product2Id));
                const transformedOppLineItems = this.transformLineItemData(uniqueOppLineItems, true)
                    .map(item => ({ ...item, IsOpportunityLineItem: true }))
                    .slice(this.quoteLineItemRowOffSet, this.quoteLineItemRowOffSet + this.quoteLineItemRowLimit);
                const newRecords = [...transformedQuoteLineItems, ...transformedOppLineItems];
                const moreDataAvailable = newRecords.length === this.quoteLineItemRowLimit;
                if (newRecords.length > 0) {
                    const uniqueItemsMap = new Map();
                    this.allQuoteLineItems.forEach(item => {
                        uniqueItemsMap.set(item.Id, item);
                    });
                    newRecords.forEach(item => {
                        uniqueItemsMap.set(item.Id, item);
                        if (!this.deselectedQuoteLineItemsSet.has(item.Id)) {
                            if (!item.IsOpportunityLineItem) {
                                this.selectedQuoteLineItemsSet.add(item.Id);
                            } else {
                                this.deselectedQuoteLineItemsSet.add(item.Id);
                            }
                        }
                        if (item.Is_Cloned__c) {
                            this.deselectedQuoteLineItemsSet.delete(item.Id);
                            this.selectedAvailableProductsSet.add(item.Id);
                        }
                    });
                    this.allQuoteLineItems = Array.from(uniqueItemsMap.values());
                    this.quoteLineItemIds = new Set(
                        this.allQuoteLineItems.map(item => item.Product2Id)
                    );
                    if (this.searchKey) {
                        this.filterProducts();
                    } else {
                        this.quoteLineItems = [...this.allQuoteLineItems];
                        this.filteredQuoteLineItems = [...this.allQuoteLineItems];
                    }
                    this.selectedQuoteLineItems = Array.from(this.selectedQuoteLineItemsSet);
                }
                target.enableInfiniteLoading = moreDataAvailable;
                this.enableQuoteLineItemLoadMore = moreDataAvailable;
                target.isLoading = false;
            })
            .catch(error => {
                this.showToast('Error', 'Error loading more line items: ' + this.reduceErrors(error), 'error');
                target.isLoading = false;
            });
    }

    async loadInitialAvailableProducts() {
        if (!this.quoteData.Pricebook2Id) {
            this.showToast('Warning', 'Pricebook ID is missing. Cannot load available products.', 'warning');
            this.availableProducts = [];
            this.isLoading = false;
            return;
        }
        this.isLoading = true;
        try {
            const oppLineItems = await getAllOpportunityLineItems({ opportunityId: this.quoteData.OpportunityId });
            const oppProductIds = new Set(oppLineItems.map(item => item.Product2Id));
            const nonOliQuoteLineItems = this.allQuoteLineItems.filter(
                item => item.IsNonOliQuoteLineItem && !oppProductIds.has(item.Product2Id) && !item.Is_Cloned__c
            );
            const result = await getProductsFromPricebook({
                pricebookId: this.quoteData.Pricebook2Id,
                limitSize: this.newProductRowLimit,
                offset: 0,
                CurrencyIsoCode: this.quoteData.CurrencyIsoCode
            });
            let pricebookProducts = this.transformProductData(result);
            if (!this.isSystemAdmin) {
                pricebookProducts = pricebookProducts.filter(product => {
                    const name = product.ProductName ? product.ProductName.toLowerCase() : '';
                    return name !== 'customization' && name !== 'asc customization';
                });
            }
            const uniqueProductsMap = new Map();
            nonOliQuoteLineItems.forEach(item => {
                if (!this.deselectedQuoteLineItemsSet.has(item.Id)) {
                    uniqueProductsMap.set(item.Product2Id, {
                        ...item,
                        Id: item.Id,
                        Quantity: item.Quantity,
                        UnitPrice: item.UnitPrice,
                        Discount: item.Discount
                    });
                }
            });
            pricebookProducts.forEach(product => {
                if (!uniqueProductsMap.has(product.Product2Id) && !this.quoteLineItemIds.has(product.Product2Id) && !oppProductIds.has(product.Product2Id)) {
                    uniqueProductsMap.set(product.Product2Id, product);
                }
            });
            const combinedProducts = Array.from(uniqueProductsMap.values());
            // Filter restricted products for non-admin users.
            // Existing QLIs with these products (loaded via allQuoteLineItems) are NOT affected —
            // this only restricts what can be newly added.
            const visibleProducts = this.isSystemAdmin
                ? combinedProducts
                : combinedProducts.filter(p => !this.restrictedProductNames.includes(p.ProductName));
            this.availableProducts = visibleProducts;
            this.allAvailableProducts = visibleProducts;
            this.filteredProducts = visibleProducts;
            const previousSelections = new Set(this.selectedAvailableProductsSet);
            this.selectedAvailableProductsSet = new Set([
                ...previousSelections,
                ...nonOliQuoteLineItems
                    .filter(item => !this.deselectedQuoteLineItemsSet.has(item.Id) && !previousSelections.has(item.Id))
                    .map(item => item.Id)
            ]);
            this.selectedAvailableProducts = Array.from(this.selectedAvailableProductsSet)
                .filter(id =>
                    combinedProducts.some(product => product.Id === id) ||
                    this.allQuoteLineItems.some(qli => qli.Id === id && !qli.Is_Cloned__c)
                );

        } catch (error) {
            console.error('Error loading available products:', error);
            this.showToast('Error', 'Error loading available products: ' + this.reduceErrors(error), 'error');
            this.availableProducts = [];
        } finally {
            this.isLoading = false;
        }
    }

    async loadMoreNewProductData(event) {
        const target = event.target;
        target.isLoading = true;
        this.newProductRowOffSet += this.newProductRowLimit;
        try {
            const oppLineItems = await getAllOpportunityLineItems({ opportunityId: this.quoteData.OpportunityId });
            const oppProductIds = new Set(oppLineItems.map(item => item.Product2Id));
            const result = await getProductsFromPricebook({
                pricebookId: this.quoteData.Pricebook2Id,
                limitSize: this.newProductRowLimit,
                offset: this.newProductRowOffSet,
                CurrencyIsoCode: this.quoteData.CurrencyIsoCode
            });
            let newRecords = this.transformProductData(result);
            if (!this.isSystemAdmin) {
                newRecords = newRecords.filter(product => {
                    const name = product.ProductName ? product.ProductName.toLowerCase() : '';
                    return name !== 'customization' && name !== 'asc customization';
                });
            }
            const moreDataAvailable = result.length === this.newProductRowLimit;
            if (newRecords.length > 0) {
                const uniqueProductsMap = new Map();
                this.allAvailableProducts.forEach(product => {
                    uniqueProductsMap.set(product.Id, product);
                });
                newRecords.forEach(product => {
                    uniqueProductsMap.set(product.Id, product);
                });
                const allProducts = Array.from(uniqueProductsMap.values());
                this.allAvailableProducts = this.isSystemAdmin
                    ? allProducts
                    : allProducts.filter(p => !this.restrictedProductNames.includes(p.ProductName));
                this.availableProducts = this.allAvailableProducts.filter(product =>
                    !this.quoteLineItemIds.has(product.Product2Id) &&
                    !oppProductIds.has(product.Product2Id) &&
                    !product.Is_Cloned__c
                );
                this.filteredProducts = [...this.availableProducts];
            }
            target.enableInfiniteLoading = moreDataAvailable;
            target.isLoading = false;
        } catch (error) {
            this.showToast('Error', 'Error loading more products: ' + this.reduceErrors(error), 'error');
            target.isLoading = false;
        }
    }

    transformLineItemData(data, isOpportunityLineItem = false) {
        return data.map(item => {
            const discount = item.Discount != null ? item.Discount : null;
            return {
                Id: item.Id,
                OpportunityLineItemId: item.OpportunityLineItemId || null,
                ProductName: item.Product2?.Name || item.Product_Name__c || '',
                Product_Name__c: item.Product_Name__c || null,
                ProductCode: item.Product2?.ProductCode || '',
                ListPrice: item.ListPrice,
                FormattedListPrice: `${item.CurrencyIsoCode} ${parseFloat(item.ListPrice).toFixed(2)}`,
                ProductDescription: isOpportunityLineItem ? item.Product2?.Description || '' : item.Product_Description__c || item.Product2?.Description || '',
                ProductFamily: item.Product2?.Family || '',
                PricebookEntryId: item.PricebookEntryId,
                Product2Id: item.Product2Id,
                CurrencyIsoCode: item.CurrencyIsoCode || this.quoteData.CurrencyIsoCode || 'USD',
                Quantity: item.Quantity != null ? item.Quantity : 1,
                UnitPrice: item.UnitPrice || item.ListPrice || 0,
                Discount: discount,
                SortOrder: item.SortOrder,
                Is_Cloned__c: item.Is_Cloned__c || false,
                Customization_Line_Item__c: !!item.Customization_Line_Item__c,
                Customization_line_item_price__c: item.Customization_line_item_price__c != null
                    ? parseFloat(item.Customization_line_item_price__c)
                    : null,
                Is_ASC_Line__c: !!item.Is_ASC_Line__c,
                Customization_Line_Item_Ref__c: item.Customization_Line_Item_Ref__c || null,
            };
        });
    }

    transformQuoteLineItemData(data) {
        return this.transformLineItemData(data, false);
    }

    transformProductData(data) {
        return data.map(item => ({
            Id: item.Id,
            ProductName: item.Product2?.Name || '',
            Product_Name__c: item.Product_Name__c || null,
            ProductCode: item.Product2?.ProductCode || '',
            ListPrice: item.UnitPrice || 0,
            FormattedListPrice: `${item.CurrencyIsoCode} ${parseFloat(item.UnitPrice || 0).toFixed(2)}`,
            ProductDescription: item.Product2?.Description || '',
            ProductFamily: item.Product2?.Family || '',
            Product2Id: item.Product2Id,
            CurrencyIsoCode: item.CurrencyIsoCode || this.quoteData.CurrencyIsoCode || 'USD',
            Quantity: 1,
            Discount: null
        }));
    }

    handleSearchChange(event) {
        this.searchKey = event.target.value;
        this.isSearching = !!this.searchKey;
        this.filterProducts();
    }

    filterProducts() {
        const searchTerm = this.searchKey.toLowerCase();
        // Opportunity Products section must ONLY ever show OLI-backed items.
        // Also hide restricted products from non-admins.
        const oppLineItemsOnly = this.allQuoteLineItems.filter(item => {
            if (item.IsOpportunityLineItem !== true) return false;
            if (!this.isSystemAdmin && this.restrictedProductNames.includes(item.ProductName)) return false;
            return true;
        });
        if (searchTerm) {
            this.filteredQuoteLineItems = oppLineItemsOnly.filter(item =>
                item.ProductName.toLowerCase().includes(searchTerm) ||
                item.ProductCode.toLowerCase().includes(searchTerm)
            );
            this.filteredProducts = this.allAvailableProducts.filter(product =>
                !this.quoteLineItemIds.has(product.Product2Id) &&
                (product.ProductName.toLowerCase().includes(searchTerm) ||
                    product.ProductCode.toLowerCase().includes(searchTerm))
            );
        } else {
            this.filteredQuoteLineItems = [...oppLineItemsOnly];
            this.filteredProducts = this.allAvailableProducts.filter(product =>
                !this.quoteLineItemIds.has(product.Product2Id)
            );
        }
        this.quoteLineItems = [...this.filteredQuoteLineItems];
        this.availableProducts = [...this.filteredProducts];
        this.selectedQuoteLineItems = Array.from(this.selectedQuoteLineItemsSet)
            .filter(id => this.allQuoteLineItems.some(item => item.Id === id));
        this.selectedAvailableProducts = Array.from(this.selectedAvailableProductsSet)
            .filter(id => this.allAvailableProducts.some(product => product.Id === id) || this.allQuoteLineItems.some(qli => qli.Id === id));
    }

    handleQuoteLineItemsSelection(event) {
        const selectedRows = event.detail.selectedRows;
        const newlySelectedIds = new Set(selectedRows.map(row => row.Id));
        const currentVisibleIds = new Set(this.quoteLineItems.map(item => item.Id));
        this.allQuoteLineItems.forEach(item => {
            const id = item.Id;
            if (currentVisibleIds.has(id)) {
                if (newlySelectedIds.has(id)) {
                    this.selectedQuoteLineItemsSet.add(id);
                    // ↓ CHANGED: use helper to clean ALL related stale IDs
                    this._cleanupDeselectedSets(item.Product2Id, id);
                } else if (!item.Is_Cloned__c) {
                    this.selectedQuoteLineItemsSet.delete(id);
                    this.deselectedQuoteLineItemsSet.add(id);
                }
            }
        });
        this.selectedQuoteLineItems = Array.from(this.selectedQuoteLineItemsSet)
            .filter(id => this.allQuoteLineItems.some(item => item.Id === id));
    }

    handleAvailableProductsSelection(event) {
        const selectedRows = event.detail.selectedRows;
        const newlySelectedIds = new Set(selectedRows.map(row => row.Id));
        const currentVisibleIds = new Set(this.availableProducts.map(item => item.Id));
        this.allAvailableProducts.forEach(product => {
            const id = product.Id;
            if (currentVisibleIds.has(id)) {
                if (newlySelectedIds.has(id)) {
                    this.selectedAvailableProductsSet.add(id);
                    // ↓ CHANGED: use helper to clean ALL related stale IDs
                    this._cleanupDeselectedSets(product.Product2Id, id);
                } else if (!this.allQuoteLineItems.some(qli => qli.Id === id && qli.Is_Cloned__c)) {
                    this.selectedAvailableProductsSet.delete(id);
                    this.deselectedQuoteLineItemsSet.add(id);
                }
            }
        });
        this.selectedAvailableProducts = Array.from(this.selectedAvailableProductsSet)
            .filter(id =>
                this.allAvailableProducts.some(product => product.Id === id) ||
                this.allQuoteLineItems.some(qli => qli.Id === id && !qli.Is_Cloned__c)
            );
    }

    handleFieldChange(event) {
        const fieldName = event.target.name || event.target.fieldName;
        let value = event.target.value;
        if (fieldName === 'BillingState' || fieldName === 'ShippingState') {
            value = value || '';
        }
        this.quoteData = { ...this.quoteData, [fieldName]: value };
    }

    reduceErrors(error) {
        if (error.body && error.body.message) {
            return error.body.message;
        } else if (error.message) {
            return error.message;
        } else if (typeof error === 'string') {
            return error;
        }
        return 'Unknown error';
    }

    showToast(title, message, variant) {
        this.dispatchEvent(
            new ShowToastEvent({
                title,
                message,
                variant
            })
        );
    }
    // ─── ADD THIS HELPER METHOD to the class ───────────────────────────────────
    _cleanupDeselectedSets(productId, itemId) {
        // Remove the direct ID
        this.deselectedQuoteLineItemsSet.delete(itemId);
        if (this.deletedClonedItems) this.deletedClonedItems.delete(itemId);

        // Remove any actual QLI IDs that match this product
        this.allActualQuoteLineItems.forEach(qli => {
            if (qli.Product2Id === productId || qli.Id === itemId) {
                this.deselectedQuoteLineItemsSet.delete(qli.Id);
                if (this.deletedClonedItems) this.deletedClonedItems.delete(qli.Id);
            }
        });

        // Remove via qliIdToOliIdMap reverse lookup
        if (this._qliIdToOliIdMap) {
            this._qliIdToOliIdMap.forEach((oliId, qliId) => {
                if (oliId === itemId) {
                    this.deselectedQuoteLineItemsSet.delete(qliId);
                    if (this.deletedClonedItems) this.deletedClonedItems.delete(qliId);
                }
            });
        }

        // Remove any allQuoteLineItems entries that match by product
        this.allQuoteLineItems.forEach(qli => {
            if (qli.Product2Id === productId) {
                this.deselectedQuoteLineItemsSet.delete(qli.Id);
                if (this.deletedClonedItems) this.deletedClonedItems.delete(qli.Id);
                if (qli._matchedQliId) {
                    this.deselectedQuoteLineItemsSet.delete(qli._matchedQliId);
                    if (this.deletedClonedItems) this.deletedClonedItems.delete(qli._matchedQliId);
                }
            }
        });
    }
    /** Recalculates the ASC line's Proposed Price (salesPrice) as 20% of the
     * sum of all remaining CQL salesPrices on the quote. */
    recalculateAscPrice() {
        const ascIndex = this.quoteItems.findIndex(
            item => item.Is_ASC_Line__c === true
        );
        if (ascIndex === -1) {
            return; // No ASC line present — nothing to recalculate
        }
        let cqlTotal = 0;
        this.quoteItems.forEach(item => {
            if (
                item.Customization_Line_Item__c === true &&
                item.Is_ASC_Line__c !== true
            ) {
                const sp = parseFloat(item.salesPrice);
                if (!isNaN(sp)) cqlTotal += sp;
            }
        });

        const newAscPrice = parseFloat((cqlTotal * 0.20).toFixed(2));
        const ascItem = { ...this.quoteItems[ascIndex] };

        ascItem.salesPrice = newAscPrice.toString();
        ascItem.Customization_line_item_price__c = newAscPrice;

        const discount = ascItem.discount === '-' ? null : ascItem.discount;
        ascItem.discountAmount = this.calculateDiscountAmount(ascItem.salesPrice, discount);
        ascItem.actualprice    = this.calculateActualPrice(ascItem.salesPrice, discount);
        ascItem.totalPrice     = this.calculateTotalPrice(ascItem.salesPrice, discount, ascItem.quantity);

        this.quoteItems = [
            ...this.quoteItems.slice(0, ascIndex),
            ascItem,
            ...this.quoteItems.slice(ascIndex + 1)
        ];

        // Keep editedQuoteItems in sync so submit picks up the new value
        const editedIndex = this.editedQuoteItems.findIndex(i => i.id === ascItem.id);
        if (editedIndex !== -1) {
            this.editedQuoteItems = [
                ...this.editedQuoteItems.slice(0, editedIndex),
                { ...this.editedQuoteItems[editedIndex], salesPrice: ascItem.salesPrice },
                ...this.editedQuoteItems.slice(editedIndex + 1)
            ];
        }

        this.calculateTotalQuotePrice();
    }

    /** Validates that no ASC line exists without at least one CQL backing it.
     * Returns { valid: boolean, message: string }.
     */
    validateAscHasCqls() {
        const ascLines = this.quoteItems.filter(
            item => item.Is_ASC_Line__c === true
        );
        if (ascLines.length === 0) {
            return { valid: true, message: '' };
        }

        const hasAnyCql = this.quoteItems.some(
            item =>
                item.Customization_Line_Item__c === true &&
                item.Is_ASC_Line__c !== true
        );
        if (hasAnyCql) {
            return { valid: true, message: '' };
        }

        // ASC present, zero CQLs — build a precise error message
        const ascDescriptions = ascLines
            .map(asc => `"${asc.productName}" (line ${asc.order})`)
            .join(', ');

        const message =
            `Cannot submit: the following ASC line${ascLines.length > 1 ? 's exist' : ' exists'} ` +
            `without any related Customization Line Items — ${ascDescriptions}. ` +
            `Please remove the ASC line before submitting.`;

        return { valid: false, message };
    }
    // renderedCallback() {
    //     if (!this.isLoaded) {
    //         const style = document.createElement('style');
    //         style.innerText = `.uiModal--medium .modal-container {
    //         width: 100% !important;
    //         max-width: 100%;
    //         min-width: 480px;
    //     }
    //     .slds-modal__content {
    //         padding: 0 !important;
    //     }
    //     .slds-modal__container {
    //         padding: 30px !important;
    //     }`;
    //         this.template.querySelector('.sticky-container')?.appendChild(style);
    //         this.isLoaded = true;
    //     }
    // }

    renderedCallback() {
    if (!this.isLoaded) {
        // Light-DOM overrides: forcibly restore the modal height chain
        // in case any prior quick action leaked global !important rules
        // onto .slds-modal__content / .slds-p-around--medium.
        const STYLE_ID = 'quoteEditQuickAction-height-fix';
        if (!document.getElementById(STYLE_ID)) {
            const globalStyle = document.createElement('style');
            globalStyle.id = STYLE_ID;
            globalStyle.innerText = `
                .uiModal[data-aura-class*="forceActionsContainer"] .slds-modal__content,
                .uiModal[data-aura-class*="forceActionsContainer"] .slds-p-around--medium {
                    height: 100% !important;
                    max-height: none !important;
                }
            `;
            document.head.appendChild(globalStyle);
        }

        // Existing shadow-DOM styles (kept as-is)
        const style = document.createElement('style');
        style.innerText = `
            .uiModal--medium .modal-container {
                width: 100% !important;
                max-width: 100%;
                min-width: 480px;
            }
            .slds-modal__content { padding: 0 !important; }
            .slds-modal__container { padding: 30px !important; }
        `;
        this.template.querySelector('.sticky-container')?.appendChild(style);
        this.isLoaded = true;
    }
}
}