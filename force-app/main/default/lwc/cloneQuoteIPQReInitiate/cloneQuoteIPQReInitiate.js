import { LightningElement, api, track, wire } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import getQuoteById from '@salesforce/apex/CustomizationLineItemController.getQuoteById';
import getOpportunityDetails from '@salesforce/apex/CustomizationLineItemController.getOpportunityDetails';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { CloseActionScreenEvent } from 'lightning/actions';
import cloneQuoteWithIPQSaleMultiSI from '@salesforce/apex/IPQDynamicFieldController.cloneQuoteWithIPQSaleMultiSI';
import getQuoteFieldValues from '@salesforce/apex/IPQDynamicFieldController.getQuoteFieldValues';
import getAccountAddress from '@salesforce/apex/IPQDynamicFieldController.getAccountAddress';
import getExistingIPQFiles from '@salesforce/apex/IPQDynamicFieldController.getExistingIPQFiles';
import createQuoteFromQuote from '@salesforce/apex/OptimizeQuoteCloneService.createQuoteFromQuote';
import getAdjustedQuoteLineItemsForClone from '@salesforce/apex/IPQDynamicFieldController.getAdjustedQuoteLineItemsForClone';
import getProductSellingModel from '@salesforce/apex/OptimizeQuoteCloneService.getProductSellingModel';
import hasCustomPermission from '@salesforce/apex/CustomizationLineItemController.hasCustomPermission';
import getPricebookForNewAccount from '@salesforce/apex/IPQDynamicFieldController.getPricebookForNewAccount';
import linkIPQAttachments from '@salesforce/apex/IPQDynamicFieldController.linkIPQAttachments';
import getFieldConfigs from '@salesforce/apex/IPQDynamicFieldController.getFieldConfigs';

export default class cloneQuoteIPQReInitiate extends NavigationMixin(LightningElement) {
    @track selectedRecordId;
    @track createdQuoteId = null;
    @track isStep1 = true;
    @track quoteData = {};
    @track currentStep = '1';
    @track isLoading = false;
    @track isIPQLLoading = false;
    @track error;
    isSystemAdmin = false;
    @track productSellingModelId = 'Annual';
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
    // ====================== FALLBACK IPQ FIELDS ======================
    ipqFieldApiNames = [
        'ACP_Integration_IXM_Link_required__c',
        'ACP_Name__c',
        'Any_advantages_with_competitor__c',
        'Application__c',
        'Authentication_Requirement__c',
        'Brief_the_customization_requirement__c',
        'Card_Support__c',
        'Competitor_Name__c',
        'Competitors_Involved__c',
        'Customer_Budget_Price_Expectation_USD__c',
        'Customization_Opportunity__c',
        'Description_of_the_project__c',
        'Devices_will_be_installed_in__c',
        'Existing_fingerprint_DB_templates_avail__c',
        'Extended_Warranty_Requirement__c',
        'Fingerprint_sensor_requirement__c',
        'Fingerprint_template_format__c',
        'Inquiry_Type__c',
        'IPQ_Urgent__c',
        'Issues_in_current_system__c',
        'No_of_devices_required__c',
        'No_of_employees__c',
        'No_of_locations__c',
        'No_of_Mobile_APP_licenses__c',
        'POC_required__c',
        'Probability__c',
        'Product_Demonstration_Required__c',
        'Project_Entry_Date__c',
        'Project_Estimated_Close_Date__c',
        'Project_Estimated_Value_USD__c',
        'Proposal_Submission_Date__c',
        'Reason_For_Urgency__c',
        'Region__c',
        'Reporting_To__c',
        'Request_and_Support_needed_from__c',
        'Request_received_from__c',
        'Requested_By__c',
        'Smart_Home_Contoller__c',
        'Specify_Exact_Panel_Details_model__c',
        'Type_of_Installation__c',
        'IPQ_Approval_Submitted__c',
        'Technical_Sales_Owner__c',
        'IPQ_Engineering_Owner__c',
        'IPQ_Sub_Stage__c',

        'End_Customer__c'

    ];
    _isOpen = true;
    _recordId;
    @api refreshKey;
    @track lastRefreshKey;
    @track Pricebook2Id;
    @track pricebookName;
    @track proposalGroups = [];
    @track dataMap = {};
    @track draftValues = {};
    @track columns = [];
    @track grandTotal = 0;
    @track showGrandTotal = true;
    @track hideCheckboxColumn = true;
    @track isSalesUser = true;
    wiredResult;
    @track hasPermission;
    @track accountAddressData = {};

    get modalTitle() {
        return 'Multi SI IPQ Clone';
    }

    @api
    set recordId(value) {
        const isNewId = value !== this._recordId;
        this._recordId = value;
        if (isNewId && value) {
            this.resetModal();
        }
    }
    get recordId() {
        return this._recordId;
    }

    connectedCallback() {
        this.checkPermission();
    }

    checkPermission() {
        hasCustomPermission({})
            .then(result => {
                this.hasPermission = result;
            })
            .catch(error => {
                console.error('Error:', error);
            });
    }

    resetModal() {
        this.currentStep = '1';
        this.createdQuoteId = null;
        this.quoteData = {};
        this.error = undefined;
        this.isLoading = false;
        this.isIPQLLoading = false;
        this.proposalGroups = [];
        this.dataMap = {};
        this.draftValues = {};
        this.grandTotal = 0;
        this.accountAddressData = {};
        this.initializeDefaultValues();
    }

    async initializeDefaultValues() {
        if (!this._recordId) {
            return;
        }
        try {
            this.isLoading = true;
            await new Promise(resolve => setTimeout(resolve, 0));

            if (Object.keys(this.quoteData).length === 0) {
                await this.fetchQuoteData(this._recordId);
            }

            if (this.quoteData.OpportunityId) {
                const opp = await getOpportunityDetails({ opportunityId: this.quoteData.OpportunityId });
                this.quoteData.opportunityName = opp.Name || '';
                this.quoteData.endCustomer = opp.End_Customer__c ? opp.End_Customer__r.Name : '';
            }
            if (this.selectedRecordId) {
                await this.populateAddressFromAccount(this.selectedRecordId);
            }

            this.prepopulateFormFields();
        } catch (error) {
            console.error('Error initializing quote data:', error);
            this.showToast('Error', 'Failed to load Quote details: ' + this.reduceErrors(error), 'error');
        } finally {
            this.isLoading = false;
        }
    }

       // ==================== FIXED: Dynamic IPQ Fields Builder ====================
    async buildFullIpqFields(baseQuoteValues) {
        const allIpqFieldsToFetch = [...this.ipqFieldApiNames].filter(Boolean);

        let originalIpqValues = {};
        if (allIpqFieldsToFetch.length > 0) {
            originalIpqValues = await getQuoteFieldValues({
                quoteId: this.recordId,
                fieldApiNames: allIpqFieldsToFetch
            });
        }

        const ipqFields = { ...originalIpqValues };

        // Override with form changes (REMOVED exclusion of QuoteAccountId)
        Object.keys(this.quoteData).forEach(key => {
            if (key === 'Name') return;   // Only skip Name
            if (!['opportunityName', 'endCustomer', 'accountName', 'pricebookName'].includes(key)) {
                if (this.quoteData[key] !== undefined && this.quoteData[key] !== null) {
                    ipqFields[key] = this.quoteData[key];
                }
            }
        });

        // Merge address data
        if (Object.keys(this.accountAddressData || {}).length > 0) {
            Object.keys(this.accountAddressData).forEach(key => {
                if (this.accountAddressData[key] !== undefined && this.accountAddressData[key] !== null) {
                    ipqFields[key] = this.accountAddressData[key];
                }
            });
        }

        // Revenue override
        if (this.hasPermission === true) {
            ipqFields.IPQ_Sub_Stage__c = 'Proposal Sent';
        }

        console.log('✅ Final ipqFields from buildFullIpqFields:', JSON.stringify(ipqFields, null, 2));
        return ipqFields;
    }

    // Fallback Apex method if wire doesn't suffice
    async fetchQuoteData(quoteId) {
        try {
            const quote = await getQuoteById({ quoteId });
            if (!quote || !quote.Id) {
                throw new Error('Quote not found.');
            }
            this.quoteData = {
                opportunityName: quote.Opportunity?.Name || '',
                accountName: quote.Account?.Name || '',
                endCustomer: '',
                OpportunityId: quote.OpportunityId,
                QuoteAccountId: quote.QuoteAccountId,
                CurrencyIsoCode: quote.CurrencyIsoCode,
                Name: `Clone of ${quote.Name}`,
                ExpirationDate: quote.ExpirationDate ? new Date(quote.ExpirationDate).toISOString().split('T')[0] : this.getExpirationDate(),
                Status: quote.Status || 'Draft',
                Review_Requested_for__c: quote.Review_Requested_for__c || '',
                Additional__c: quote.Additional__c || '',
                ContactId: quote.ContactId,
                BillingName: quote.BillingName || quote.Account?.Name || '',
                BillingCountry: quote.BillingCountry || quote.Account?.BillingCountry || '',
                BillingStreet: quote.BillingStreet || quote.Account?.BillingStreet || '',
                BillingCity: quote.BillingCity || quote.Account?.BillingCity || '',
                BillingState: quote.BillingState || quote.Account?.BillingState || '',
                BillingPostalCode: quote.BillingPostalCode || quote.Account?.BillingPostalCode || '',
                ShippingName: quote.ShippingName || quote.Account?.Name || '',
                ShippingCountry: quote.ShippingCountry || quote.Account?.ShippingCountry || '',
                ShippingStreet: quote.ShippingStreet || quote.Account?.ShippingStreet || '',
                ShippingCity: quote.ShippingCity || quote.Account?.ShippingCity || '',
                ShippingState: quote.ShippingState || quote.Account?.ShippingState || '',
                ShippingPostalCode: quote.ShippingPostalCode || quote.Account?.ShippingPostalCode || '',
                Pricebook2Id: quote.Pricebook2Id,
                pricebookName: quote.Pricebook2?.Name || ''
            };
            this.selectedRecordId = quote.QuoteAccountId;
            this.Pricebook2Id = quote.Pricebook2Id;
            this.pricebookName = quote.Pricebook2?.Name || '';
            if (!this.quoteData.ExpirationDate) {
                this.quoteData.ExpirationDate = this.getExpirationDate();
            }
        } catch (error) {
            console.error('Error fetching Quote details:', error);
            throw error;
        }
    }

    getExpirationDate() {
        const today = new Date();
        today.setDate(today.getDate() + 30);
        return today.toISOString().split('T')[0];
    }

    prepopulateFormFields() {
        requestAnimationFrame(() => {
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
        });
    }

    closeModal() {
        this.dispatchEvent(new CloseActionScreenEvent());

    }

    handleSuccess(event) {
        this.createdQuoteId = event.detail.id;
        this.dispatchEvent(
            new ShowToastEvent({
                title: 'Success',
                message: 'Quote cloned successfully!',
                variant: 'success'
            })
        );
        this.dispatchEvent(new CustomEvent('success', { detail: this.createdQuoteId }));
        this.closeModal();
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
            const recordPicker = this.template.querySelector('lightning-record-picker');
            if (recordPicker && this.selectedRecordId) {
                this.quoteData.QuoteAccountId = this.selectedRecordId;
            }
        }
    }

    async createNewQuote() {
    this.isLoading = true;
    this.saveFormValuesToQuoteData();

    if (!this.quoteData.Name || this.quoteData.Name.trim() === '') {
        this.showErrorToast({ body: { message: 'Quote Name is required' } });
        this.isLoading = false;
        return;
    }
    if (!this.quoteData.Pricebook2Id) {
        this.showErrorToast({ body: { message: 'Pricebook is not set.' } });
        this.isLoading = false;
        return;
    }

    try {
        // Fetch base fields from original quote
        const quoteFieldsToCopy = [
            'Name', 'OpportunityId', 'QuoteAccountId', 'Status', 'ExpirationDate',
            'Review_Requested_for__c', 'Additional__c', 'ContactId', 'BillingName',
            'BillingCountry', 'BillingStreet', 'BillingCity', 'BillingState',
            'BillingPostalCode', 'ShippingName', 'ShippingCountry', 'ShippingStreet',
            'ShippingCity', 'ShippingState', 'ShippingPostalCode', 'Pricebook2Id',
            'CurrencyIsoCode', 'IPQ_Sub_Stage__c', 'End_Customer__c', 'IPQ_Approval_Submitted__c', 'IPQ_Number__c'
        ];

        const baseQuoteValues = await getQuoteFieldValues({
            quoteId: this.recordId,
            fieldApiNames: quoteFieldsToCopy
        });

        // Validation: Billing Account must be different
        const originalAccountId = baseQuoteValues.QuoteAccountId;
        const newAccountId = this.selectedRecordId || this.quoteData.QuoteAccountId || '';
        if (newAccountId === originalAccountId && originalAccountId && newAccountId.trim() !== '') {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Validation Error',
                message: 'Billing Account must be different from the original quote.',
                variant: 'error'
            }));
            this.isLoading = false; // ✅ Fixed: was missing here before
            return;
        }

        // Clone IPQ files (common for both paths)
        let contentDocumentIds = [];
        try {
            const existingIPQFiles = await getExistingIPQFiles({ quoteId: this.recordId });
            contentDocumentIds = existingIPQFiles.map(file => file.ContentDocumentId);
            console.log(`DEBUG: Cloning ${contentDocumentIds.length} IPQ files`);
        } catch (fileError) {
            // ✅ Fixed: only warn here, do NOT reset isLoading — we're still mid-execution
            console.warn('Warning: Could not fetch IPQ attachments:', fileError);
        }

        // ==================== DYNAMIC IPQ FIELDS ====================
        let ipqFields = await this.buildFullIpqFields(baseQuoteValues);
        ipqFields.Name = this.quoteData.Name;

        // Force new selected Account into ipqFields for BOTH paths
        ipqFields.QuoteAccountId = newAccountId;

        console.log('DEBUG: Final ipqFields for clone:', JSON.stringify(ipqFields));
        console.log('this.hasPermission==>' + this.hasPermission);

        if (this.hasPermission == false) {
            // ==================== SALES PATH ====================
            const adjustedLineItems = await getAdjustedQuoteLineItemsForClone({
                originalQuoteId: this.recordId,
                newPricebookId: this.Pricebook2Id,
                currencyCode: baseQuoteValues.CurrencyIsoCode || 'USD'
            });

            const newQuoteId = await cloneQuoteWithIPQSaleMultiSI({
                originalQuoteId: this.recordId,
                baseQuoteFields: baseQuoteValues,
                ipqFields: ipqFields,
                contentDocumentIds: contentDocumentIds,
                isMultiSI: true,
                isDraft: false,
                adjustedLineItems: adjustedLineItems
            });

            this.createdQuoteId = newQuoteId;

            this[NavigationMixin.Navigate]({
                type: 'standard__recordPage',
                attributes: { recordId: newQuoteId, objectApiName: 'Quote', actionName: 'view' }
            });

            this.dispatchEvent(new ShowToastEvent({
                title: 'Success',
                message: 'Sales Quote cloned successfully with new pricebook pricing. Customization prices preserved.',
                variant: 'success'
            }));
            this.dispatchEvent(new CustomEvent('success', { detail: newQuoteId }));
            this.closeModal();

        } else {
            // ==================== REVENUE PATH (PST) ====================
            const adjustedLineItems = await getAdjustedQuoteLineItemsForClone({
                originalQuoteId: this.recordId,
                newPricebookId: this.Pricebook2Id,
                currencyCode: baseQuoteValues.CurrencyIsoCode || 'USD'
            });

            const sellingModels = await getProductSellingModel();

            // Defensive critical fields
            if (!ipqFields.Name) ipqFields.Name = this.quoteData.Name;
            if (!ipqFields.OpportunityId) ipqFields.OpportunityId = this.quoteData.OpportunityId;
            if (!ipqFields.Pricebook2Id) ipqFields.Pricebook2Id = this.Pricebook2Id;
            if (!ipqFields.Status) ipqFields.Status = 'Draft';
            if (!ipqFields.CurrencyIsoCode) ipqFields.CurrencyIsoCode = baseQuoteValues.CurrencyIsoCode || 'USD';
            if (!ipqFields.QuoteAccountId) ipqFields.QuoteAccountId = newAccountId;

            console.log('ipqFields==>' + JSON.stringify(ipqFields, null, 2));

            const result = await createQuoteFromQuote({
                newQuoteName: ipqFields.Name,
                opportunityId: this.quoteData.OpportunityId,
                quoteAccountId: newAccountId,
                pricebookId: this.Pricebook2Id,
                currencyCode: baseQuoteValues.CurrencyIsoCode || 'USD',
                lineItems: adjustedLineItems,
                productSellingModelId: this.productSellingModelId,
                quoteFields: ipqFields,
                originalQuoteId: this.recordId
            });

            if (!result.success) {
                throw new Error(result.errors || 'PST API failed');
            }

            const newQuoteId = result.quoteId;
            this.createdQuoteId = newQuoteId;

            if (contentDocumentIds.length > 0 && newQuoteId) {
                try {
                    await linkIPQAttachments({
                        quoteId: newQuoteId,
                        contentDocumentIds: contentDocumentIds
                    });
                    console.log(`✅ Successfully linked ${contentDocumentIds.length} IPQ files to Revenue Quote: ${newQuoteId}`);
                } catch (linkError) {
                    console.error('Failed to link IPQ files to new Revenue Quote:', linkError);
                    this.showToast('Warning', 'Quote created successfully, but IPQ files could not be attached.', 'warning');
                }
            }

            this[NavigationMixin.Navigate]({
                type: 'standard__recordPage',
                attributes: {
                    recordId: newQuoteId,
                    objectApiName: 'Quote',
                    actionName: 'view'
                }
            }, true);

            setTimeout(() => {
                this.dispatchEvent(new ShowToastEvent({
                    title: 'Success',
                    message: 'Revenue Quote cloned successfully with new pricebook pricing and files. Customization prices preserved.',
                    variant: 'success'
                }));
                this.dispatchEvent(new CustomEvent('success', { detail: newQuoteId }));
                this.closeModal();
            }, 300);
        }

    } catch (error) {
        console.error('Error during Multi SI clone:', JSON.stringify(error));
        console.error('Error during Multi SI clone:', JSON.stringify(error?.message));
        this.handleApiError(error.message || error, 'Multi SI clone');
    } finally {
        // ✅ Fixed: finally is on the OUTER try/catch only, resets after everything completes or errors
        this.isLoading = false;
    }
}

    showSuccessToast(message = 'Quote saved successfully!') {
        this.dispatchEvent(
            new ShowToastEvent({
                title: 'Success',
                message,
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

    // === UPDATED: handleRecordSelection - now uses Multi SI address logic ===
    async handleRecordSelection(event) {
        console.log('handleRecordSelection called with recordId: ' + JSON.stringify(event.detail));
        this.selectedRecordId = event.detail.recordId;
        this.quoteData.QuoteAccountId = this.selectedRecordId;

        if (this.selectedRecordId) {
            // NEW: Fetch the correct Pricebook from the NEW Account
            try {
                this.populateAddressFromAccount(this.selectedRecordId);
                const pbResult = await getPricebookForNewAccount({
                    accountId: this.selectedRecordId,
                    isRevenuePath: this.hasPermission   // true = Revenue (Price_Book_revenue__c), false = Sales (Price_Book__c)
                });

                if (pbResult.Pricebook2Id) {
                    this.Pricebook2Id = pbResult.Pricebook2Id;
                    this.pricebookName = pbResult.PricebookName || '';
                    this.quoteData.Pricebook2Id = pbResult.Pricebook2Id;

                    console.log('✅ Pricebook updated for new Account:', {
                        path: this.hasPermission ? 'Revenue' : 'Sales',
                        newPricebookId: this.Pricebook2Id,
                        newPricebookName: this.pricebookName
                    });
                } else {
                    console.warn('⚠ No Pricebook found on the new Account. Falling back to original.');
                    // Optional: you can throw a toast if you want to force the user to set it on the Account
                }
            } catch (err) {
                console.error('Error fetching pricebook for new account:', err);
                this.showToast('Warning', 'Could not load Pricebook for the new Billing Account. Using original pricebook.', 'warning');
            }
        } else {
            this.accountAddressData = {};
        }

    }

    // === NEW METHOD: populateAddressFromAccount (cherry-picked & adapted from IPQForm Multi SI) ===
    async populateAddressFromAccount(accountId) {
        try {
            console.log('DEBUG: Fetching address details for account Id:', accountId);
            const addressData = await getAccountAddress({ accountId });

            console.log('DEBUG: Received account address data:', JSON.stringify(addressData));
            this.quoteData.BillingName = addressData.BillingName ?? this.quoteData.BillingName;
            this.quoteData.BillingStreet = addressData.BillingStreet ?? this.quoteData.BillingStreet;
            this.quoteData.BillingCity = addressData.BillingCity ?? this.quoteData.BillingCity;
            this.quoteData.BillingState = addressData.BillingState ?? this.quoteData.BillingState;
            this.quoteData.BillingPostalCode = addressData.BillingPostalCode ?? this.quoteData.BillingPostalCode;
            this.quoteData.BillingCountry = addressData.BillingCountry ?? this.quoteData.BillingCountry;
            this.quoteData.ShippingName = addressData.ShippingName ?? this.quoteData.ShippingName;
            this.quoteData.ShippingStreet = addressData.ShippingStreet ?? this.quoteData.ShippingStreet;
            this.quoteData.ShippingCity = addressData.ShippingCity ?? this.quoteData.ShippingCity;
            this.quoteData.ShippingState = addressData.ShippingState ?? this.quoteData.ShippingState;
            this.quoteData.ShippingPostalCode = addressData.ShippingPostalCode ?? this.quoteData.ShippingPostalCode;
            this.quoteData.ShippingCountry = addressData.ShippingCountry ?? this.quoteData.ShippingCountry;
            console.log('DEBUG: quoteData after address population:', JSON.stringify(this.quoteData));
            this.accountAddressData = { ...addressData };
            // Sync UI (lightning-input-field values)
            this.prepopulateFormFields();
        } catch (error) {
            console.error('Error fetching account address:', error);
            this.showToast('Error', 'Failed to load address details for the selected account.', 'error');
        }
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

    reduceErrors(errors) {
        if (!Array.isArray(errors)) {
            errors = [errors];
        }
        return errors.map(error => {
            if (typeof error === 'string') return error;
            if (error.message) return error.message;
            if (error.body && error.body.message) return error.body.message;
            return JSON.stringify(error);
        }).join(', ');
    }

    // === MINIMAL FIX: Missing method that was causing error on every field change ===
    handleFieldChange(event) {
        const fieldName = event.target.fieldName || event.target.name;
        if (fieldName && event.detail.value !== undefined) {
            this.quoteData[fieldName] = event.detail.value;
        }
    }

    renderedCallback() {
        if (this.refreshKey !== this.lastRefreshKey) {
            this.lastRefreshKey = this.refreshKey;
            this.refreshData();
        }
        if (!this.isLoaded) {
            const style = document.createElement('style');
            style.innerText = `
                .uiModal--medium .modal-container {
                    width: 100% !important;
                    max-width: 100%;
                    min-width: 480px;
                    overflow: hidden;
                }
                .slds-modal__content {
                    padding: 0 !important
                    
                    height: calc(95vh - 120px);
                }
                .slds-modal__container {
                    padding: 30px !important;
                    overflow: hidden;
                }
                .ipq-step-wrapper, .customization-step-wrapper {
                    height: 100%;
                    overflow-y: auto;
                    padding: 1rem;
                }
                /* Prevent double scrollbars */
                .outer-modal {
                    height: 100%;
                    overflow: hidden;
                }
            `;
            this.template.querySelector('.sticky-container')?.appendChild(style);
            this.isLoaded = true;
        }
    }

    async refreshData() {
        if (this._recordId) {
            await this.initializeDefaultValues();
        }
    }
}