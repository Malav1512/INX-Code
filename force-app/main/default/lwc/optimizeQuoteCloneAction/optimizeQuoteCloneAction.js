import { LightningElement, api, track, wire } from 'lwc';

import getQuoteDetails from '@salesforce/apex/QuoteInfoService.getQuoteDetails';
import getQuoteDetailsMap from '@salesforce/apex/QuoteInfoService.getQuoteDetailsMap';
import getQuoteLineItems from '@salesforce/apex/QuoteInfoService.getQuoteLineItems';
import getPricebookFromAccount from '@salesforce/apex/QuoteInfoService.getPricebookFromAccount';
import getCurrencyFromOpportunity from '@salesforce/apex/QuoteInfoService.getCurrencyFromOpportunity';
import createQuoteFromQuote from '@salesforce/apex/OptimizeQuoteCloneService.createQuoteFromQuote';
import getAccountDetails from '@salesforce/apex/QuoteInfoService.getAccountDetails';
import USER_ID from '@salesforce/user/Id';

import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { NavigationMixin } from 'lightning/navigation';
import getProductSellingModel from '@salesforce/apex/OptimizeQuoteCloneService.getProductSellingModel';
import getMissingProducts from '@salesforce/apex/OptimizeQuoteCloneService.getMissingProducts'; // Changed line: Imported new Apex method getMissingProducts
import Honeywell_Account_Name from '@salesforce/label/c.Honeywell_Account_Name';

export default class OptimizeQuoteCloneAction extends NavigationMixin(LightningElement) {

    @track step1 = true;
    @track step2 = false;
    @track newQuoteName = '';
    @track opportunityId = '';
    @track QuoteAccountId = '';
    @track pricebookId = null;
    @track currencyCode = null;
    @track lineItems = [];
    @track draftValues = [];
    @track account;
    @track showSellingModal = false;
    @track ProductSellingModelId = '';
    @track productSellingModels;
    @track isSaving = false;
    @track missingProducts = []; // Changed line: Added new tracked property for missing products
    @track missingColumns = [ // Changed line: Added columns for missing products datatable
        { label: 'Product Id', fieldName: 'Id', type: 'text' },
        { label: 'Product Name', fieldName: 'Name', type: 'text' }
    ];
    @track columns = [
        { label: 'Product', fieldName: 'Product2Id', type: 'text', editable: false },
        { label: 'PBE Id', fieldName: 'PricebookEntryId', type: 'text', editable: false },
        { label: 'Quantity', fieldName: 'Quantity', type: 'number', editable: true },
        { label: 'Unit Price', fieldName: 'UnitPrice', type: 'currency', editable: true },
        { label: 'Start Date', fieldName: 'StartDate', type: 'date', editable: true },
        { label: 'End Date', fieldName: 'EndDate', type: 'date', editable: true },
        { label: 'Subscription Term', fieldName: 'SubscriptionTerm', type: 'number', editable: true },
        { label: 'Billing Frequency', fieldName: 'BillingFrequency', type: 'text', editable: true }
    ];
    @track quoteData = {
        Name: '',
        ExpirationDate: '',
        OpportunityId: '',
        QuoteAccountId: '',
        Status: '',
        //AccountId: '', // Billing Account
        Review_Requested_for__c: '',
        End_Customer__c: '',
        //Quote_Award_Status__c: '',
        Additional__c: '',
        Quote_Status_Date__c: '',
        CurrencyIsoCode: '',
        Tax: null,
        LumpsumDiscount__c: null,
        ShippingHandling: null,
        ContactId: '',
        Phone: '',
        Email: '',
        Fax: '',
        BillingName: '',
        BillingCountry: '',
        BillingStreet: '',
        BillingCity: '',
        BillingState: '',
        BillingPostalCode: '',
        ShippingName: '',
        ShippingCountry: '',
        ShippingStreet: '',
        ShippingCity: '',
        ShippingState: '',
        ShippingPostalCode: '',
        Notes__c: ''
    };
    //@track isLoading = false;
    _recordId;
    @api
    get recordId() {
        return this._recordId;
    }

    set recordId(value) {
        this._recordId = value;
        console.log('🔄 recordId SET:', value);

        if (value) {
            this.loadQuoteData();
        }
    }

    // get disableUiStyle() {
    //     return this.isLoading ? 'pointer-events:none; opacity:0.6;' : '';
    // }

    connectedCallback() {
        console.log('⚡ connectedCallback fired. recordId=', this.recordId);

        if (this.recordId) {
            this.loadQuoteData();
        }
    }

    loadQuoteData() {
        console.log("🚀 loadQuoteData Called | recordId:", this.recordId);
        if (!this.recordId) {
            console.warn('⚠ loadQuoteData called WITHOUT recordId');
            return;
        }
        // Load Quote Header
        getQuoteDetailsMap({ quoteId: this.recordId })
            .then(data => {
                console.log("📌 Quote Details:", JSON.stringify(data));
                if (!data) {
                    this.showToast("Error", "Quote not found.", "error");
                    return;
                }
                this.newQuoteName = (data.Naxme ? data.Name + ' - Copy' : '');

                // Populate quoteData — now all fields are guaranteed to exist (even if null)
                this.quoteData = {
                    Name: data.Name,
                    ExpirationDate: data.ExpirationDate,
                    OpportunityId: data.OpportunityId,
                    QuoteAccountId: data.QuoteAccountId,
                    Status: 'Draft',
                    //AccountId: data.AccountId || data.QuoteAccountId,
                    Review_Requested_for__c: data.Review_Requested_for__c,
                    End_Customer__c: data.End_Customer__c,
                    //Quote_Award_Status__c: data.Quote_Award_Status__c,
                    Additional__c: data.Additional__c,
                    Quote_Status_Date__c: data.Quote_Status_Date__c,
                    CurrencyIsoCode: data.CurrencyIsoCode,
                    Tax: data.Tax,
                    LumpsumDiscount__c: data.LumpsumDiscount__c,
                    ShippingHandling: data.ShippingHandling,
                    ContactId: data.ContactId,
                    Phone: data.Phone,
                    Email: data.Email,
                    Fax: data.Fax,
                    BillingName: data.AccountName || '',
                    BillingStreet: data.BillingStreet || '',
                    BillingCity: data.BillingCity || '',
                    BillingState: data.BillingState || '',
                    BillingPostalCode: data.BillingPostalCode || '',
                    BillingCountry: data.BillingCountry || '',
                    ShippingName: data.AccountName || '',
                    ShippingStreet: data.ShippingStreet || '',
                    ShippingCity: data.ShippingCity || '',
                    ShippingState: data.ShippingState || '',
                    ShippingPostalCode: data.ShippingPostalCode || '',
                    ShippingCountry: data.ShippingCountry || '',
                    Notes__c: data.Notes__c || ''
                };

                console.log('quoteData populated:', JSON.stringify(this.quoteData));
                console.log('quoteData:', this.quoteData);

                this.opportunityId = data.OpportunityId;
                this.QuoteAccountId = data.QuoteAccountId;

                this.pricebookId = data.Pricebook2Id;
                this.currencyCode = data.CurrencyIsoCode;

                // Check if Quote Billing Account has no Pricebook
                if (!this.pricebookId) {
                    this.showToast(
                        "Missing Pricebook",
                        "The Billing Account on this Quote does not have a Pricebook assigned. Please assign a Pricebook to the Account before cloning the Quote.",
                        "error"
                    );
                    return;
                }
                // NEW: Fetch account details for initial load to populate billing/shipping addresses and selling model
                if (this.QuoteAccountId) {
                    this.fetchAccountDetailsForInitialLoad(this.QuoteAccountId);
                }


            })
            .catch(error => {
                console.error("Error loading Quote Details:", error);
                this.showToast("Error", this.extractError(error), "error");
            });

        // Load QLIs
        getQuoteLineItems({ quoteId: this.recordId })
            .then(data => {
                console.log("Quote Line Items:", JSON.stringify(data));

                this.lineItems = data.map(r => ({
                    Id: r.Id,
                    Product2Id: r.Product2Id,
                    PricebookEntryId: r.PricebookEntryId,
                    Quantity: r.Quantity,
                    UnitPrice: r.UnitPrice,
                    StartDate: r.StartDate,
                    EndDate: r.EndDate,
                    Discount: r.Discount,
                    SubscriptionTerm: r.SubscriptionTerm,
                    BillingFrequency: r.BillingFrequency,
                    Product_Name__c: r.Product_Name__c,
                    Product_Description__c: r.Product_Description__c // Changes for Product Name and Description 
                    //SortOrder: r.SortOrder
                }));
            })
            .catch(error => {
                console.error("Error loading QLIs:", error);
                this.showToast("Error", this.extractError(error), "error");
            });
            console.log('Lineitems:', this.lineItems);
    }

    // =====================================================
    // ACCOUNT LOOKUP → Get Pricebook
    // =====================================================
    handleAccountLookup(event) {
        let selected = event.detail.value;
        this.QuoteAccountId = Array.isArray(selected) ? selected[0] : selected;
        console.log('🏢 Account Selected:', this.QuoteAccountId);

        getPricebookFromAccount({ accountId: this.QuoteAccountId })
            .then(pbId => {
                this.pricebookId = pbId;
                console.log('📘 Loaded Pricebook:', pbId);
            })
            .catch(error => {
                console.error(" Error fetching Pricebook:", JSON.stringify(error));
            });
        // ONLY CALL THE NEW METHOD
        getAccountDetails({ accountId: this.QuoteAccountId })
            .then(result => {
                if (result) {
                    console.log('Full Account Result:', result);

                    this.pricebookId = result.Price_Book_revenue__c;           // ← Now correct
                    if (!this.pricebookId) {
                        this.showToast(
                            "Missing Pricebook",
                            "The selected Billing Account does not have a Pricebook assigned. Please update the Account before continuing.",
                            "error"
                        );
                        return;
                    }
                    this.account = result;                             // ← Full account
                    // Populate Billing & Shipping fields safely (blank if null/undefined)
                    this.quoteData = {
                        ...this.quoteData,
                        BillingName: result.Name || '',
                        BillingStreet: result.BillingStreet || '',
                        BillingCity: result.BillingCity || '',
                        BillingState: result.BillingState || '',
                        BillingPostalCode: result.BillingPostalCode || '',
                        BillingCountry: result.BillingCountry || '',
                        ShippingName: result.Name || '',
                        ShippingStreet: result.ShippingStreet || '',
                        ShippingCity: result.ShippingCity || '',
                        ShippingState: result.ShippingState || '',
                        ShippingPostalCode: result.ShippingPostalCode || '',
                        ShippingCountry: result.ShippingCountry || ''
                    };

                    console.log('Address fields populated from Account:', this.quoteData);
                    // Add shipping fields too if needed

                    // Dynamic check for Honeywell account by name (case-insensitive)
                    if (result.Price_Book_revenue__c && result.Price_Book_revenue__c === Honeywell_Account_Name) {
                        this.showSellingModal = true;
                        this.loadgetProductSellingModel();
                    }
                    else {
                        this.showSellingModal = false;
                    }
                    console.log('🏢 showSellingModal Selected:', this.showSellingModal);
                } else {
                    console.log('No account found');
                }
            })
            .catch(error => {
                console.error('Error fetching account details:', JSON.stringify(error));
                // Optional: show toast
            });
    }

    /**
     * Fetch account details for initial load to populate billing/shipping addresses
     * and determine if selling model options should be shown.
     * This is called when the screen loads with a pre-filled Billing Account.
     */
    fetchAccountDetailsForInitialLoad(accountId) {
        if (!accountId) return;

        console.log('🏢 Fetching account details for initial load:', accountId);

        getAccountDetails({ accountId: accountId })
            .then(result => {
                if (result) {
                    console.log('Initial Load - Full Account Result:', result);

                    this.pricebookId = result.Price_Book_revenue__c;
                    this.account = result;

                    // Populate Billing & Shipping fields (only if not already populated from quote)
                    // We check if the current values are empty to avoid overwriting quote-specific addresses
                    const shouldUpdateAddresses = !this.quoteData.BillingStreet && !this.quoteData.ShippingStreet;

                    if (shouldUpdateAddresses) {
                        this.quoteData = {
                            ...this.quoteData,
                            BillingName: result.BillingName || this.quoteData.BillingName || '',
                            BillingStreet: result.BillingStreet || this.quoteData.BillingStreet || '',
                            BillingCity: result.BillingCity || this.quoteData.BillingCity || '',
                            BillingState: result.BillingState || this.quoteData.BillingState || '',
                            BillingPostalCode: result.BillingPostalCode || this.quoteData.BillingPostalCode || '',
                            BillingCountry: result.BillingCountry || this.quoteData.BillingCountry || '',
                            ShippingName: result.ShippingName || this.quoteData.ShippingName || '',
                            ShippingStreet: result.ShippingStreet || this.quoteData.ShippingStreet || '',
                            ShippingCity: result.ShippingCity || this.quoteData.ShippingCity || '',
                            ShippingState: result.ShippingState || this.quoteData.ShippingState || '',
                            ShippingPostalCode: result.ShippingPostalCode || this.quoteData.ShippingPostalCode || '',
                            ShippingCountry: result.ShippingCountry || this.quoteData.ShippingCountry || ''
                        };
                        console.log('Initial Load - Address fields populated from Account:', this.quoteData);
                    }

                    // Dynamic check for Honeywell account by name (case-insensitive)
                    if (result.Price_Book_revenue__c && result.Price_Book_revenue__c === Honeywell_Account_Name) {
                        this.showSellingModal = true;
                        this.loadgetProductSellingModel();
                    } else {
                        this.showSellingModal = false;
                    }
                    console.log('🏢 Initial Load - showSellingModal:', this.showSellingModal);
                } else {
                    console.log('Initial Load - No account found');
                }
            })
            .catch(error => {
                console.error('Error fetching account details for initial load:', JSON.stringify(error));
            });
    }

    handleOpportunityLookup(event) {
        let selected = event.detail.value;
        this.opportunityId = Array.isArray(selected) ? selected[0] : selected;

        console.log('📈 Opportunity Selected:', this.opportunityId);

        getCurrencyFromOpportunity({ opportunityId: this.opportunityId })
            .then(cur => {
                this.currencyCode = cur;
                console.log('💱 Updated Currency:', cur);
            })
            .catch(error => {
                console.error(" Error fetching currency:", error);
            });
    }

    handleProductSellingModelChange(event) {
        this.ProductSellingModelId = event.detail.value;
        //this.ProductSellingModelId = Array.isArray(selected) ? selected[0] : selected;

        console.log('📈 ProductSellingModelId Selected:', this.ProductSellingModelId);

        // Changed lines: Added logic to fetch missing products when selling model changes
        // if (this.ProductSellingModelId && this.pricebookId && this.currencyCode && this.lineItems.length > 0) {
        //     const productIds = this.lineItems.map(li => li.Product2Id);
        //     getMissingProducts({
        //         productIds: productIds,
        //         pricebookId: this.pricebookId,
        //         currencyCode: this.currencyCode,
        //         productSellingModelId: this.ProductSellingModelId
        //     })
        //         .then(data => {
        //             this.missingProducts = data;
        //         })
        //         .catch(error => {
        //             console.error("Error loading missing products:", error);
        //             this.showToast("Error", this.extractError(error), "error");
        //         });
        // } else {
        //     this.missingProducts = [];
        // }
    }

    handleFieldChange(event) {
        const fieldName = event.target.fieldName || event.target.name;
        const value = event.target.value;

        if (fieldName) {
            this.quoteData = { ...this.quoteData, [fieldName]: value };

            // Sync critical fields back to old properties (for Apex)
            if (fieldName === 'OpportunityId') this.opportunityId = value;
            if (fieldName === 'QuoteAccountId' || fieldName === 'AccountId') {
                this.QuoteAccountId = value;
                // Trigger pricebook & selling model logic
                this.handleAccountLookup({ detail: { value } });
            }
            if (fieldName === 'Name') this.newQuoteName = value;
        }
    }
    loadgetProductSellingModel() {
        getProductSellingModel()
            .then(data => {
                this.productSellingModels = data.map(psm => ({
                    label: psm.Name,
                    value: psm.Id
                }));
                this.error = undefined;
            }).catch(error => {
                //console.error("Error loading QLIs:", error);
                //this.showToast("Error", this.extractError(error), "error");
            });
    }

    handleInputChange(event) {
        const field = event.target.dataset.field;

        console.log('✏ handleInputChange fired:', field, '→', event.target.value);

        if (field) {
            this[field] = event.target.value;
        }
    }

    // =====================================================
    // TABLE SAVE HANDLER
    // =====================================================
    handleTableSave(event) {

        // **** NEW CHANGE ****//
        if (!this.pricebookId) {
            this.showToast("Error", "Pricebook not selected. Please select Account again.", "error");
            return;
        }

        if (!this.currencyCode) {
            this.showToast("Error", "Currency is missing. Select Opportunity again.", "error");
            return;
        }

        const updates = event.detail.draftValues;

        updates.forEach(row => {
            const idx = this.lineItems.findIndex(i => i.Id === row.Id);
            if (idx > -1) {
                this.lineItems[idx] = { ...this.lineItems[idx], ...row };
            }
        });

        this.draftValues = [];
        this.showToast("Saved", "Updates saved locally.", "success");
    }

    // =====================================================
    // NEXT / PREVIOUS STEPS
    // =====================================================
    goToStep2() {
        if (!this.newQuoteName) {
            return this.showToast("Missing", "Enter a Quote Name", "warning");
        }
        this.step1 = false;
        this.step2 = true;
    }

    goToStep1() {
        this.step1 = true;
        this.step2 = false;
    }

    // =====================================================
    // 🟢 FINAL SAVE → CALL APEX API SERVICE
    // =====================================================

    handleSave() {
        console.log("💾 handleSave() fired");
        this.isSaving = true;   // START local loader + disable buttons

        const payload = this.lineItems.map(li => ({
            Id: li.Id,
            Product2Id: li.Product2Id,
            PricebookEntryId: li.PricebookEntryId,
            Quantity: li.Quantity ?? null,
            UnitPrice: li.UnitPrice ?? null,
            StartDate: li.StartDate ?? null,
            EndDate: li.EndDate ?? null,
            Discount: li.Discount ?? null,
            SubscriptionTerm: li.SubscriptionTerm ?? null,
            BillingFrequency: li.BillingFrequency ?? null,
            Product_Name__c: li.Product_Name__c ?? null,
            Product_Description__c: li.Product_Description__c ?? null //  Change For Product Name and Description
            //SortOrder: li.SortOrder ?? null
        }));

        console.log("📦 Payload Sent to Apex:", JSON.stringify(payload, null, 2));

        // const quoteFieldsWithUser = {
        //     ...this.quoteData
        //     CreatedById: USER_ID
        // };

        createQuoteFromQuote({
            newQuoteName: this.newQuoteName,
            opportunityId: this.opportunityId,
            quoteAccountId: this.QuoteAccountId,
            pricebookId: this.pricebookId,
            currencyCode: this.currencyCode,
            lineItems: payload,
            productSellingModelId: this.ProductSellingModelId,
            quoteFields: this.quoteData , // NEW: Pass all captured fields
            //quoteFields: quoteFieldsWithUser ,
            originalQuoteId : this.recordId 
        })
            .then(result => {
                console.log("📥 Apex Result:", JSON.stringify(result));

                if (result.success) {
                    this.showToast("Success", "Quote Created", "success");

                    this[NavigationMixin.Navigate]({
                        type: "standard__recordPage",
                        attributes: {
                            recordId: result.quoteId,
                            objectApiName: "Quote",
                            actionName: "view"
                        }
                    });
                } else {
                    this.showToast("Error", JSON.stringify(result.errors), "error");
                }
            })
            .catch(error => {
                console.error("❌ Save Failed:", error);
                this.showToast("Error", this.extractError(error), "error");
            })
            .finally(() => {
                this.isSaving = false;   // STOP loader
            });
    }


    extractError(err) {
        return err?.body?.message || JSON.stringify(err);
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }
}