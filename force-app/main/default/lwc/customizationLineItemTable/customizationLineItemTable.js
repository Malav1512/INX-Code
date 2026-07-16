import { LightningElement, api, track, wire } from 'lwc';
import deleteLineItems from '@salesforce/apex/CustomizationLineItemController.deleteLineItems';
import renumberProposals from '@salesforce/apex/CustomizationLineItemController.renumberProposals';
import getCommentHistory from '@salesforce/apex/CustomizationLineItemController.getCommentHistory';
import getIPQStage from '@salesforce/apex/CustomizationLineItemController.getIPQStage';
import getLineItems from '@salesforce/apex/CustomizationLineItemController.getLineItems';
import getUserAccess from '@salesforce/apex/CustomizationLineItemController.getUserAccess';
import saveLineItems from '@salesforce/apex/CustomizationLineItemController.saveLineItems';
import sendBackToEngineering from '@salesforce/apex/CustomizationLineItemController.sendBackToEngineering';
import sendToTechnicalSales from '@salesforce/apex/CustomizationLineItemController.sendToTechnicalSales';
import createQuoteLineItemsFromCustomizations from '@salesforce/apex/CustomizationLineItemController.createQuoteLineItemsFromCustomizations';
import getCustomizationLineItems from '@salesforce/apex/CustomizationLineItemController.getCustomizationLineItems';
import saveFinalizationData from '@salesforce/apex/CustomizationLineItemController.saveFinalizationData';
import { updateRecord, getRecord } from 'lightning/uiRecordApi';
import TIMELINE_FIELD from '@salesforce/schema/Quote.Timeline__c';
import ADDITIONAL_LICENSE_FIELD from '@salesforce/schema/Quote.Additional_License__c';
import ONSITE_VISIT_FIELD from '@salesforce/schema/Quote.Onsite_Visit__c';
import REMOTE_CONFIG_FIELD from '@salesforce/schema/Quote.Remote_Config__c';
import NOTES_FIELD from '@salesforce/schema/Quote.Notes__c';
import BACK_TO_ENGINEERING_FIELD from '@salesforce/schema/Quote.Back_to_Engineering__c';
import IPQ_ENGINEERING_OWNER_FIELD from '@salesforce/schema/Quote.IPQ_Engineering_Owner__c';
import processSubmit from '@salesforce/apex/IPQProcessHandler.handleSubmitToCEO';
import { notifyRecordUpdateAvailable } from 'lightning/uiRecordApi';
import createRevenueCloudQuoteLineItemsFromCustomizations from '@salesforce/apex/CustomizationLineItemController.createRevenueCloudQuoteLineItemsFromCustomizations';
import { refreshApex } from '@salesforce/apex';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import hasCustomPermission from '@salesforce/apex/CustomizationLineItemController.hasCustomPermission';
const EFFORT_COLUMNS = [
    { label: 'Description', fieldName: 'Description__c', type: 'text', editable: true, wrapText: true, initialWidth: 200 },
    { label: 'Dev Efforts\n(Mandays)', fieldName: 'Development_Efforts__c', type: 'number', editable: true, wrapText: true, initialWidth: 120, cellAttributes: { alignment: 'center' } },
    { label: 'QA Efforts\n(Mandays)', fieldName: 'QA_Efforts__c', type: 'number', editable: true, wrapText: true, initialWidth: 120, cellAttributes: { alignment: 'center' } },
    { label: 'Documentation Efforts\n(Mandays)', fieldName: 'Documentation_Efforts__c', type: 'number', editable: true, wrapText: true, initialWidth: 150, cellAttributes: { alignment: 'center' } },
    { label: 'Other Efforts\n(Mandays)', fieldName: 'Other_Efforts__c', type: 'number', editable: true, wrapText: true, initialWidth: 120, cellAttributes: { alignment: 'center' } },
    { label: 'Total Efforts\n(Mandays)', fieldName: 'Total_Efforts__c', type: 'number', initialWidth: 120, cellAttributes: { alignment: 'center' } }
];

export default class CustomizationLineItem extends LightningElement {
    @api recordId;
    @track shownProposals = [];
    @track dataMap = {};
    @track draftValues = {};
    @track proposalGroups = [];
    @track columns = [];
    @track selectedRowsByProp = {};
    @track isCEO = false;
    @track isTechnicalSales = false;
    @track isEngineering = false;
    @track isSalesUser = false;
    @track showNewLineItem = false;
    @track hideCheckboxColumn = true;
    @track showCreateQLIButton = false;
    @track globalSelectedIds = new Set();
    @track showSendBackModal = false;
    @track ceoComment = '';
    @track grandTotal = 0;
    @track showGrandTotal = false;
    @track commentHistory = [];
    @track showCommentHistory = false;
    @track isExecutiveReview = false;
    @track showCEOButtons = false;
    @track engineeringOwnerId;
    showSendToEngModal = false;
    showIPQRejectModal = false;
    showBypassToCEOModal = false;
    showSubmitToCEOModal = false;
    @track showMultiProposalWarningModal = false;
    @track multiProposalSelectedCount = 0;
    @track multiProposalNames = '';
    @track showProposalFinalizationModal = false;
    @track proposalFinalizationData = [];
    @track activeProposalSection = [];
    lineItemsData;
    wiredLineItemsResult;
    @track proposalGroups = [];
    @track backToEngineering = false;
    @track sendBackComment = '';
    @track showSendBackCommentModal = false;
    @track timeline = '';
    @track additionalLicense = '';
    @track onsiteVisit = false;
    @track remoteConfig = false;
    @track notes = '';
    @track showProposalDetails = false;
    @track proposalDetailsData = [];
    @track activeDetailsSection = [];
    @track currentIPQStage = '';
    @track hasPermission;
    wiredResult;
    stageWireResult;
    @track activeEditingProp = null;
    @track showNewLineItemModal = false;
    @track newLineItemProp = null;
    @track newLineItemDescription = '';
    @track newLineItemTechRemarks = '';
    @track newLineItemEngRemarks = '';
    @track newLineItemDev = 0;
    @track newLineItemQA = 0;
    @track newLineItemDoc = 0;
    @track newLineItemOther = 0;
    @track isSavingNewLineItem = false;
    @track isEditMode = false;
    @track editingRowId = null;
    @track newLineItemRate = 0;
    stylesApplied = false;
    @track isRigidLayout = false;
    tableTotalMinWidth = 1280;
    cachedUserAccess;
    // Tracks which proposal has already started conversion to QLIs.
    // Once set, all other proposals are locked from selection.
    @track activeProposal = null;

    get noSelections() {
        return this.globalSelectedIds.size === 0 && this.currentIPQStage == 'Proposal Sent';
    }

    get hasNoLineItems() {
        return this.shownProposals.every(prop => {
            const items = this.dataMap[prop] || [];
            return items.length === 0;
        });
    }

    get columnWidthsMode() {
        return 'fixed';
    }
    get isEngineeringEstimationStage() {
        return this.currentIPQStage === 'Engineering Estimation';
    }

    get isCurrentUserEngineeringInEstimation() {
        return this.isEngineering && this.isEngineeringEstimationStage;
    }

    get canEditLineItemsInThisStage() {
        return this.isCurrentUserEngineeringInEstimation;
    }

    get effortFieldsAreEditable() {
        if (this.isTechnicalSales && this.currentIPQStage === 'Scoping & Discovery') {
            return true;
        }
        return this.canEditLineItemsInThisStage && !this.isReadOnlyStage;
    }

    get canAddNewLineItem() {
        if (this.isProposalLocked) return false;
        if (this.isSalesUser) return false;

        if (this.currentIPQStage === 'Engineering Estimation') {
            return this.isEngineering;
        }
        if (this.isTechnicalSales) {
            return this.currentIPQStage === 'Scoping & Discovery';
        }
        return false;
    }

    // Global flag — true if ANY proposal has unsaved changes.
    get hasUnsavedChanges() {
        return this.activeEditingProp !== null;
    }
    get saveButtonLabel() {
        return this.isSavingNewLineItem ? 'Saving...' : 'Save';
    }
    get newLineItemTotalEfforts() {
        return (Number(this.newLineItemDev) || 0) +
            (Number(this.newLineItemQA) || 0) +
            (Number(this.newLineItemDoc) || 0) +
            (Number(this.newLineItemOther) || 0);
    }

    get newLineItemModalTitle() {
        return this.isEditMode ? `Edit Line Item — Proposal ${this.newLineItemProp}` : `New Line Item — Proposal ${this.newLineItemProp}`;
    }
    get isDescriptionEditableInModal() {
        return !this.isReadOnlyStage;
    }
    get areEffortsEditableInModal() {
        return this.effortFieldsAreEditable;
    }
    get effortsDisabledInModal() {
        return !this.effortFieldsAreEditable;
    }

    get descriptionDisabledInModal() {
        return this.isReadOnlyStage;
    }

    get techRemarksDisabledInModal() {
        return !this.canEditTechRemarksInModal;
    }

    get engRemarksDisabledInModal() {
        return !this.canEditEngRemarksInModal;
    }

    get showProposalTotal() {
        return this.showGrandTotal
            && this.currentIPQStage !== 'Scoping & Discovery'
            && this.currentIPQStage !== 'Engineering Estimation';
    }

    isProposalBeingEdited(prop) {
        return this.activeEditingProp !== null && this.activeEditingProp === prop;
    }

    // Returns true for proposals OTHER than the one being edited (i.e. they are locked).
    isProposalLocked_byEdit(prop) {
        return this.activeEditingProp !== null && this.activeEditingProp !== prop;
    }

    // Call this whenever a draft change or new row is introduced for a proposal.
    markProposalEditing(prop) {
        this.activeEditingProp = prop;
    }

    // Call this to clear the editing lock (after save / cancel).
    clearEditingState() {
        this.activeEditingProp = null;
    }

    // Show the standard warning toast when the user tries to act on a locked proposal/button.
    showUnsavedChangesWarning() {
        const prop = this.activeEditingProp;
        this.dispatchEvent(
            new ShowToastEvent({
                title: 'Unsaved Changes',
                message: prop
                    ? `Please save or cancel your changes in Proposal ${prop} before performing this action.`
                    : 'Please save your changes before performing this action.',
                variant: 'warning'
            })
        );
    }

    connectedCallback() {
        this.checkPermission();
        window.addEventListener('resize', this.handleResize);
    }

    disconnectedCallback() {
        window.removeEventListener('resize', this.handleResize);
    }

    handleResize = () => {
        const currentSize = window.innerWidth < this.tableTotalMinWidth;
        if (this.isRigidLayout !== currentSize) {
            this.isRigidLayout = currentSize;
            if (this.cachedUserAccess) {
                this.wiredUserAccess(this.cachedUserAccess);
            }
        }
    };

    checkPermission() {
        hasCustomPermission({})
            .then(result => {
                this.hasPermission = result;
            })
            .catch(error => {
                console.error('Error:', error);
            });
    }
    get isCEOInExecutiveReview() {
        return this.isCEO && this.currentIPQStage === 'Executive Review';
    }

    // Updated by Amit on 31st March 2026
    @wire(getCustomizationLineItems, { quoteId: '$recordId' })
    wiredLineItems(result) {
        this.wiredLineItemsResult = result;
        if (result.data) {
            this.lineItemsData = result.data;
            console.log('Line Items for finalization:', this.lineItemsData);
            this.prepareProposalDetailsData();
        } else if (result.error) {
            console.error('Error fetching line items for finalization:', result.error);
        }
    }

    @wire(getUserAccess)
    wiredUserAccess({ error, data }) {
        this.cachedUserAccess = { error, data };
        if (data) {
            const profileName = data.profileName || '';
            const roleName = data.roleName || '';
            this.isRLMSystemAdmin = data.isRLMSystemAdmin === true;
            const hasEngPS = data.hasEngineeringPS === true;
            const hasManagementPS = data.hasManagementPS === true;
            const hasTechnicalSalesPS = data.hasTechnicalSalesPS === true;
            const haslSalesPS = data.haslSalesPS === true;
            if (this.isRLMSystemAdmin) {
                this.isEngineering = true;
                this.isCEO = true;
                this.isTechnicalSales = true;
                this.isSalesUser = true;
            } else {
                this.isEngineering = hasEngPS;
                //this.isCEO = ((roleName === 'CEO' || hasManagementPS) && !this.isEngineering);
                this.isCEO = ((hasManagementPS) && !this.isEngineering);
                this.isTechnicalSales = ((profileName === 'Technical Sales' || roleName === 'Technical Sales' || hasTechnicalSalesPS) && !this.isEngineering);
                this.isSalesUser = haslSalesPS;
            }

            this.isSalesUser = haslSalesPS;

            this.hideCheckboxColumn = !this.isTechnicalSales && !this.isSalesUser;
            this.showNewLineItem = this.canAddNewLineItem;
            this.showCreateQLIButton = this.isSalesUser && this.currentIPQStage == 'Proposal Sent';
            this.showGrandTotal = this.isCEO || this.isTechnicalSales || this.isSalesUser;
            this.showCommentHistory = this.isCEO || this.isTechnicalSales || this.isEngineering || hasManagementPS || this.isSalesUser;
            let tempColumns = [];
            if (this.isSalesUser) {
                //          SALES USER → minimal view
                tempColumns = [
                    {
                        label: 'Description',
                        fieldName: 'Description__c',
                        type: 'text',
                        wrapText: true,
                        editable: false,
                        minWidth: 320
                    },
                    {
                        label: 'Total Cost',
                        fieldName: 'Total__c',
                        type: 'currency',
                        cellAttributes: { alignment: 'right' },
                        initialWidth: 120
                    },
                    {
                        label: 'Technical Remarks',
                        fieldName: 'Tech_Sales_Remarks__c',
                        type: 'text',
                        wrapText: true,
                        editable: false,
                        minWidth: 220
                    },
                    {
                        label: 'Engineering Remarks',
                        fieldName: 'Engineering_Remarks__c',
                        type: 'text',
                        wrapText: true,
                        editable: false,
                        minWidth: 220
                    }
                ];
            } else {
                //    NON-SALES users (Engineering / TS / CEO)
                tempColumns.push({
                    label: 'Description',
                    fieldName: 'Description__c',
                    type: 'text',
                    wrapText: true,
                    editable: false,
                    minWidth: 320
                });
                const effortColumns = [
                    {
                        label: 'Dev Efforts\n(Mandays)',
                        fieldName: 'Development_Efforts__c',
                        type: 'number',
                        editable: this.effortFieldsAreEditable,
                        cellAttributes: {
                            alignment: 'center'
                        },
                        initialWidth: 110
                    },
                    {
                        label: 'QA Efforts\n(Mandays)',
                        fieldName: 'QA_Efforts__c',
                        type: 'number',
                        editable: this.effortFieldsAreEditable,
                        cellAttributes: {
                            alignment: 'center'
                        },
                        initialWidth: 110
                    },
                    {
                        label: 'Documentation Efforts\n(Mandays)',
                        fieldName: 'Documentation_Efforts__c',
                        type: 'number',
                        editable: this.effortFieldsAreEditable,
                        cellAttributes: {
                            alignment: 'center'
                        },
                        initialWidth: 135
                    },
                    {
                        label: 'Other Efforts\n(Mandays)',
                        fieldName: 'Other_Efforts__c',
                        type: 'number',
                        editable: this.effortFieldsAreEditable,
                        cellAttributes: {
                            alignment: 'center'
                        },
                        initialWidth: 110
                    }
                ];

                if (!this.isSalesUser) {
                    effortColumns.push({
                        label: 'Total Efforts\n(Mandays)',
                        fieldName: 'Total_Efforts__c',
                        type: 'number',
                        editable: false,
                        cellAttributes: { alignment: 'center' },
                        initialWidth: 110
                    });
                }

                tempColumns = tempColumns.concat(effortColumns);
                const canEditTechRemarks = !this.isReadOnlyStage &&
                    (this.isTechnicalSales && (this.currentIPQStage === 'Scoping & Discovery' || this.currentIPQStage === 'Proposal Finalization'));

                const canEditEngRemarks = !this.isReadOnlyStage &&
                    (this.isEngineering && this.currentIPQStage === 'Engineering Estimation');

                const showEngCol = !(this.isTechnicalSales && this.currentIPQStage === 'Scoping & Discovery');
                const hideTechForEng = this.isEngineering && this.currentIPQStage === 'Engineering Estimation';

                // Standard Rate — CEO Executive Review only
                if (this.isCEO && this.currentIPQStage === 'Executive Review') {
                    tempColumns.push({
                        label: 'Standard Rate',
                        fieldName: 'Standard_Rate__c',
                        type: 'currency',
                        editable: false,
                        initialWidth: 120,
                        cellAttributes: { alignment: 'center' },
                        typeAttributes: {
                            minimumFractionDigits: 0,
                            maximumFractionDigits: 0
                        }
                    });
                }

                // Actual Rate — CEO only
                if (this.isCEO) {
                    tempColumns.push({
                        label: 'Actual Rate\n(per day)',
                        fieldName: 'Rates__c',
                        type: 'currency',
                        editable: this.isRatesEditable,
                        initialWidth: 120,
                        cellAttributes: { alignment: 'center' },
                        typeAttributes: {
                            minimumFractionDigits: 0,
                            maximumFractionDigits: 0
                        }
                    });
                }

                // Total — CEO / TS / Sales, not in early stages
                if ((this.isCEO || this.isTechnicalSales || this.isSalesUser) &&
                    this.currentIPQStage !== 'Scoping & Discovery' &&
                    this.currentIPQStage !== 'Engineering Estimation') {
                    tempColumns.push({
                        label: 'Total\n',
                        fieldName: 'Total__c',
                        type: 'currency',
                        initialWidth: 100,
                        cellAttributes: { alignment: 'center' },
                        typeAttributes: {
                            minimumFractionDigits: 0,
                            maximumFractionDigits: 0
                        }
                    });
                }

                // ── Tech Remarks — show for everyone except pure Engineering in Estimation
               // if (!hideTechForEng) {
                    tempColumns.push({
                        label: 'Technical Remarks',
                        fieldName: 'Tech_Sales_Remarks__c',
                        type: 'text',
                        wrapText: true,
                        editable: false,
                        minWidth: 220
                    });
                //}

                // ── Eng Remarks — hide for Tech Sales in Scoping & Discovery
                if (showEngCol) {
                    tempColumns.push({
                        label: 'Engineering Remarks',
                        fieldName: 'Engineering_Remarks__c',
                        type: 'text',
                        wrapText: true,
                        editable: false,
                        minWidth: 220
                    });
                }

                // ── Row Actions ──────────────────────────────────────────────────────
                let rowActions = [];
                if (this.isTechnicalSales &&
                    (this.currentIPQStage === 'Scoping & Discovery' || this.currentIPQStage === 'Proposal Finalization')) {
                    rowActions = [
                        { label: 'Edit', name: 'edit' },
                        { label: 'Delete', name: 'delete' }
                    ];
                } else if (this.isCurrentUserEngineeringInEstimation && !this.isProposalLocked) {
                    rowActions = [
                        { label: 'Edit', name: 'edit' },
                        { label: 'Delete', name: 'delete' }
                    ];
                } else if (this.isCEO && this.currentIPQStage === 'Executive Review') {
                    rowActions = [
                        { label: 'Edit', name: 'edit' }
                    ];
                } else if (this.isRLMSystemAdmin) {
                    rowActions = [
                        { label: 'Edit', name: 'edit' },
                        { label: 'Delete', name: 'delete' }
                    ];
                }

                if (rowActions.length > 0) {
                    tempColumns.push({
                        type: 'action',
                        typeAttributes: { rowActions: rowActions }
                    });
                }
            }
            // Calculate total minimum width of the table
            let totalMinWidth = this.hideCheckboxColumn ? 0 : 50;
            tempColumns.forEach(col => {
                if (col.initialWidth) {
                    totalMinWidth += col.initialWidth;
                } else if (col.minWidth) {
                    totalMinWidth += col.minWidth;
                } else if (col.type === 'action') {
                    totalMinWidth += 50;
                } else {
                    totalMinWidth += 100;
                }
            });

            this.tableTotalMinWidth = totalMinWidth;
            const forceRigidLayout = window.innerWidth < totalMinWidth;
            this.isRigidLayout = forceRigidLayout;

            this.columns = tempColumns.map(col => {
                const updatedCol = { ...col };
                if (forceRigidLayout && !updatedCol.initialWidth && updatedCol.minWidth) {
                    updatedCol.initialWidth = updatedCol.minWidth;
                }
                return {
                    ...updatedCol,
                    cellAttributes: {
                        ...(updatedCol.cellAttributes || {}),
                        class: { fieldName: 'rowClass' }
                    }
                };
            });

        } else if (error) {
            console.error('Error fetching user access:', error);
            this.isEngineering = true;
            this.isSalesUser = false;
            this.isCEO = false;
            this.isTechnicalSales = false;
            this.hideCheckboxColumn = true;
            this.showNewLineItem = false;
            this.showGrandTotal = false;
            this.showCommentHistory = false;
            this.showCreateQLIButton = false;
            this.columns = [...EFFORT_COLUMNS];
        }
    }

    @wire(getRecord, {
        recordId: '$recordId',
        fields: [
            TIMELINE_FIELD,
            ADDITIONAL_LICENSE_FIELD,
            ONSITE_VISIT_FIELD,
            REMOTE_CONFIG_FIELD,
            NOTES_FIELD,
            BACK_TO_ENGINEERING_FIELD,
            IPQ_ENGINEERING_OWNER_FIELD
        ]
    })
    wiredQuote({ error, data }) {
        if (data) {
            this.timelineValue = data.fields.Timeline__c?.value;
            this.additionalLicenseValue = data.fields.Additional_License__c?.value;
            this.onsiteVisitValue = data.fields.Onsite_Visit__c?.value;
            this.remoteConfigValue = data.fields.Remote_Config__c?.value;
            this.notesValue = data.fields.Notes__c?.value;
            this.backToEngineering = data.fields.Back_to_Engineering__c?.value || false;
            this.engineeringOwnerId = data.fields.IPQ_Engineering_Owner__c?.value;
        } else if (error) {
            console.error('Error loading Quote fields →', error);
            this.showProposalDetails = false;
        }
    }

    // change by malav
    @wire(getIPQStage, { quoteId: '$recordId' })
    wiredStage(result) {
        this.stageWireResult = result;
        if (result.data) {
            const previousStage = this.currentIPQStage;
            this.currentIPQStage = result.data;
            this.isExecutiveReview = result.data === 'Executive Review';

            // Only rebuild columns if stage actually changed
            if (previousStage !== this.currentIPQStage) {
                this.wiredUserAccess({
                    data: {
                        profileName: '',
                        roleName: '',
                        hasEngineeringPS: this.isEngineering,
                        hasManagementPS: this.isCEO,
                        hasTechnicalSalesPS: this.isTechnicalSales,
                        haslSalesPS: this.isSalesUser,
                        isRLMSystemAdmin: this.isRLMSystemAdmin
                    }
                });
            }

            this.prepareProposalDetailsData();
        } else if (result.error) {
            console.error('Error fetching IPQ stage:', result.error);
        }
    }

    @wire(getCommentHistory, { quoteId: '$recordId' })
    wiredComments({ error, data }) {
        if (data) this.commentHistory = data;
        else if (error) console.error(error);
    }

    get showBackToEngineeringButton() {
        return this.isCEO && this.isExecutiveReview && this.engineeringOwnerId;
    }

    get showSendToTechSalesButton() {
        return this.isCEO && this.isExecutiveReview;
    }

    @wire(getLineItems, { quoteId: '$recordId' })
    wiredItems(result) {
        this.wiredResult = result;
        if (result.data) {
            this.processData(result.data);
        } else if (result.error) {
            console.error(result.error);
        }
    }
    get showIPQRejectButton() {
        return (
            (this.isTechnicalSales && this.currentIPQStage === 'Scoping & Discovery') ||
            (this.isCEO && this.currentIPQStage === 'Executive Review')
        );
    }

    get showSendToEngineeringButton() {
        return this.isTechnicalSales && this.currentIPQStage === 'Scoping & Discovery';
    }

    get showBypassToCEOButton() {
        return this.isTechnicalSales && this.currentIPQStage === 'Scoping & Discovery';
    }

    get isProposalLocked() {
        return this.currentIPQStage === 'Proposal Sent' ||
            this.currentIPQStage === 'IPQ Submitted' ||
            this.currentIPQStage === 'IPQ Rejected';
    }

    get isReadOnlyStage() {
        const stage = this.currentIPQStage;
        if (stage === 'IPQ Submitted' || stage === 'IPQ Rejected' || stage === 'Proposal Sent' ||
            stage === 'Proposal Revision' || stage === 'Closed - Won' || stage === 'Closed - Lost') {
            return true;
        }
        if (stage === 'Scoping & Discovery') {
            return !this.isTechnicalSales;
        }
        if (stage === 'Engineering Estimation') {
            return !this.isEngineering;
        }
        if (stage === 'Executive Review') {
            return !this.isCEO;
        }
        if (stage === 'Proposal Finalization') {
            return !this.isTechnicalSales;
        }
        return true;
    }

    get isRatesEditable() {
        return this.currentIPQStage === 'Executive Review' && this.isCEO;
    }
    get showFinalizeProposalButton() {
        return this.isTechnicalSales && this.currentIPQStage === 'Proposal Finalization';
    }

    get showNewLineItemTechRemarks() {
        return this.canEditTechRemarksInModal;
    }

    get showNewLineItemEngRemarks() {
        return this.canEditEngRemarksInModal;
    }

    get showNewLineItemRate() {
        return this.isCEO && this.currentIPQStage === 'Executive Review';
    }

    get ratesDisabledInModal() {
        return !this.isRatesEditable;
    }

    get canEditTechRemarksInModal() {
        return this.isTechnicalSales && (this.currentIPQStage === 'Scoping & Discovery' || this.currentIPQStage === 'Proposal Finalization');
    }

    get canEditEngRemarksInModal() {
        return this.isEngineering && this.currentIPQStage === 'Engineering Estimation';
    }

    get showMergeButton() {
        return this.isTechnicalSales && !this.isProposalLocked && this.currentIPQStage === 'Scoping & Discovery';
    }
    get showSubmitToCEOButton() {
        return this.isEngineering && this.currentIPQStage === 'Engineering Estimation';
    }

    get showAddProposal() {
        return !this.isProposalLocked &&
            !this.isSalesUser &&
            !this.isCEO &&
            (
                (this.isTechnicalSales && this.currentIPQStage === 'Scoping & Discovery') ||
                (this.isEngineering && this.currentIPQStage === 'Engineering Estimation')
            );
    }

    // ── REMARKS HELPER ──────────────────────────────────────────
    // Builds the virtual display field shown in the Remarks column.
    // Tech Sales sees: "Tech Sales: X\nEng: Y"  (read-only combined)
    // Each role's editable fieldName points to their own field only.
    buildCombinedRemarks(item) {
        const ts = (item.Tech_Sales_Remarks__c || '').trim();
        const eng = (item.Engineering_Remarks__c || '').trim();
        let combined = '';
        if (ts) combined += 'Tech Sales: ' + ts;
        if (ts && eng) combined += '\n';
        if (eng) combined += 'Eng: ' + eng;
        // Persist combined string back to Remarks__c so it's available
        // everywhere in Salesforce (reports, other components, etc.)
        item.Remarks__c = combined;
        return combined;
    }

    cloneLineItemRecord(item) {
        const itemCopy = { ...item };
        itemCopy.rowClass = itemCopy.Converted__c ? 'grayed-out-row' : '';
        itemCopy.Remarks_Combined__c = this.buildCombinedRemarks(itemCopy);
        return itemCopy;
    }

    getProposalLineItemsFromWire(prop) {
        if (!this.wiredResult?.data) {
            return (this.dataMap[prop] || []).map(item => this.cloneLineItemRecord(item));
        }
        return this.wiredResult.data
            .filter(item => String(item.Proposal__c) === String(prop))
            .map(item => this.cloneLineItemRecord(item));
    }

    mergeDraftValues(existingDrafts, incomingDrafts) {
        const merged = [...(existingDrafts || [])];
        (incomingDrafts || []).forEach(draft => {
            const index = merged.findIndex(d => d.Id === draft.Id);
            if (index >= 0) {
                merged[index] = { ...merged[index], ...draft };
            } else {
                merged.push({ ...draft });
            }
        });
        return merged;
    }

    processData(data) {
        const proposals = new Set();
        const dataMap = {};

        let activeProposal = null;
        for (const item of data) {
            if (item.Converted__c === true && item.Proposal__c) {
                activeProposal = item.Proposal__c;
                break;
            }
        }
        this.activeProposal = activeProposal;

        data.forEach(item => {
            const prop = item.Proposal__c;
            if (prop) {
                proposals.add(prop);
                if (!dataMap[prop]) dataMap[prop] = [];

                const cloned = this.cloneLineItemRecord(item);

                if (activeProposal && String(prop) !== String(activeProposal)) {
                    cloned.rowClass = 'grayed-out-row';
                }

                dataMap[prop].push(cloned);
            }
        });

        this.shownProposals = Array.from(proposals).sort((a, b) => Number(a) - Number(b));
        this.dataMap = dataMap;
        this.draftValues = {};
        this.selectedRowsByProp = {};
        this.globalSelectedIds = new Set();

        this.shownProposals.forEach(prop => {
            if (!this.dataMap[prop]) this.dataMap[prop] = [];
            this.draftValues[prop] = [];
            this.selectedRowsByProp[prop] = [];
        });
        this.clearEditingState();
        this.calculateAllTotals();
    }

    calculateAllTotals() {
        let grandSum = 0;
        this.proposalGroups = this.shownProposals.map(prop => {
            const data = this.dataMap[prop] || [];
            const draftValues = this.draftValues[prop] || [];
            const mergedData = data.map(row => {
                const draft = draftValues.find(d => d.Id === row.Id);
                if (draft) {
                    let mergedRow = { ...row, ...draft };
                    mergedRow.Total_Efforts__c =
                        (Number(mergedRow.Development_Efforts__c) || 0) +
                        (Number(mergedRow.QA_Efforts__c) || 0) +
                        (Number(mergedRow.Documentation_Efforts__c) || 0) +
                        (Number(mergedRow.Other_Efforts__c) || 0);
                    if (mergedRow.Rates__c != null) {
                        mergedRow.Total__c = mergedRow.Rates__c * mergedRow.Total_Efforts__c;
                    }
                    mergedRow.Remarks_Combined__c = this.buildCombinedRemarks(mergedRow);
                    return mergedRow;
                }
                return row;
            });

            const total = mergedData.reduce((sum, item) => {
                return sum + (Number(item.Total__c) || 0);
            }, 0);
            grandSum += total;
            const proposalDetail = (this.proposalDetailsData || []).find(
                d => String(d.proposalNumber) === String(prop)
            ) || null;
            const isEditingThis = this.isProposalBeingEdited(prop);
            const isLockedByOther = this.isProposalLocked_byEdit(prop);
            const sectionClass = isLockedByOther
                ? 'proposal-section proposal-section--locked'
                : 'proposal-section';
            return {
                prop,
                data,
                draftValues: draftValues,
                selectedRows: this.selectedRowsByProp[prop] || [],
                total,
                proposalDetail,
                isEditingThis,
                isLockedByOther,
                sectionClass
            };
        });
        this.grandTotal = grandSum;
    }

    handleCellChange(event) {
        const prop = event.target.dataset.prop;
        if (!prop) return;
        if (this.activeEditingProp !== null && this.activeEditingProp !== prop) {
            this.showUnsavedChangesWarning();
            return;
        }
        this.markProposalEditing(prop);
        const incomingDrafts = event.detail.draftValues;
        if (!incomingDrafts || incomingDrafts.length === 0) return;

        this.draftValues = {
            ...this.draftValues,
            [prop]: this.mergeDraftValues(this.draftValues[prop], incomingDrafts)
        };
        this.calculateAllTotals();
    }

    async handleSave(event) {
        const prop = event.target.dataset.prop;
        const drafts = event.detail.draftValues;
        const MAX_DESCRIPTION_LENGTH = 131072;
        let validationError = '';
        if (this.isReadOnlyStage) {
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Read Only',
                    message: 'Editing is not allowed once the proposal is sent.',
                    variant: 'error'
                })
            );
            return;
        }
        drafts.forEach(draft => {
            if (draft.Description__c && draft.Description__c.length > MAX_DESCRIPTION_LENGTH) {
                validationError = `Description is too long (${draft.Description__c.length}/${MAX_DESCRIPTION_LENGTH} characters).`;
            }
            const hasNegative = (draft.Development_Efforts__c < 0) ||
                (draft.QA_Efforts__c < 0) ||
                (draft.Documentation_Efforts__c < 0) ||
                (draft.Other_Efforts__c < 0) ||
                (draft.Rates__c < 0);

            if (hasNegative) {
                validationError = 'Effort values and Rates cannot be negative.';
            }
        });
        if (validationError) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Validation Error',
                message: validationError,
                variant: 'error'
            }));
            return;
        }
        const itemsToSave = drafts.map(draft => {
            let item = { ...draft };
            if (item.Id && item.Id.startsWith('new-')) {
                delete item.Id;
                item.Quote__c = this.recordId;
                item.Proposal__c = prop;
            }
            // Strip virtual field — never send to Apex
            delete item.Remarks_Combined__c;
            const currentRow = (this.dataMap[prop] || []).find(r => r.Id === item.Id) || {};
            const mergedForRemarks = { ...currentRow, ...item };
            const ts = (mergedForRemarks.Tech_Sales_Remarks__c || '').trim();
            const eng = (mergedForRemarks.Engineering_Remarks__c || '').trim();
            let combined = '';
            if (ts) combined += 'Tech Sales: ' + ts;
            if (ts && eng) combined += '\n';
            if (eng) combined += 'Eng: ' + eng;
            item.Remarks__c = combined;
            item.Total_Efforts__c =
                (item.Development_Efforts__c || 0) +
                (item.QA_Efforts__c || 0) +
                (item.Documentation_Efforts__c || 0) +
                (item.Other_Efforts__c || 0);
            if (item.Rates__c != null) {
                item.Total__c = item.Rates__c * item.Total_Efforts__c;
            }
            return item;
        });
        try {
            await saveLineItems({ items: itemsToSave });
            this.dispatchEvent(new ShowToastEvent({ title: 'Success', message: 'Line items saved successfully', variant: 'success' }));
            this.draftValues[prop] = [];
            this.clearEditingState();
            await refreshApex(this.wiredResult);
            const renumberMap = this.computeProposalRenumberMap(this.shownProposals);
            if (Object.keys(renumberMap).length > 0) {
                await renumberProposals({
                    quoteId: this.recordId,
                    proposalRenumberMap: renumberMap
                });
                const newDataMap = {};
                const newDraftValues = {};
                const newSelectedRows = {};

                this.shownProposals = this.shownProposals.map(oldProp => {
                    const newProp = renumberMap[oldProp] || oldProp;
                    newDataMap[newProp] = (this.dataMap[oldProp] || []).map(item => ({
                        ...item,
                        Proposal__c: newProp
                    }));
                    newDraftValues[newProp] = this.draftValues[oldProp] || [];
                    newSelectedRows[newProp] = this.selectedRowsByProp[oldProp] || [];
                    return newProp;
                });

                this.dataMap = newDataMap;
                this.draftValues = newDraftValues;
                this.selectedRowsByProp = newSelectedRows;
                this.calculateAllTotals();
            }

        } catch (error) {
            this.dispatchEvent(new ShowToastEvent({ title: 'Error', message: 'Error saving line items', variant: 'error' }));
        }
    }

    handleDraftCancel(event) {
        const prop = event.target.dataset.prop;
        if (prop) {
            this.draftValues = { ...this.draftValues, [prop]: [] };
            const restoredRows = this.getProposalLineItemsFromWire(prop).filter(
                item => !item.Id || !item.Id.startsWith('new-')
            );
            this.dataMap = { ...this.dataMap, [prop]: restoredRows };
        } else {
            this.draftValues = {};
            if (this.wiredResult?.data) {
                this.processData(this.wiredResult.data);
            }
        }
        this.clearEditingState();
        this.calculateAllTotals();
    }

    handleAddLineItem(event) {
        const prop = event.target.dataset.prop;
        if (this.activeEditingProp !== null && this.activeEditingProp !== prop) {
            this.showUnsavedChangesWarning();
            return;
        }
        this.isEditMode = false;
        this.editingRowId = null;
        this.newLineItemProp = prop;
        this.newLineItemDescription = '';
        this.newLineItemTechRemarks = '';
        this.newLineItemEngRemarks = '';
        this.newLineItemDev = 0;
        this.newLineItemQA = 0;
        this.newLineItemDoc = 0;
        this.newLineItemOther = 0;
        this.newLineItemRate = 0;
        this.showNewLineItemModal = true;
    }

    handleNewLineItemFieldChange(event) {
        const field = event.target.dataset.field;
        const value = event.target.value;

        if (field === 'Description__c') {
            this.newLineItemDescription = value;
        } else if (field === 'Tech_Sales_Remarks__c') {
            this.newLineItemTechRemarks = value;
        } else if (field === 'Engineering_Remarks__c') {
            this.newLineItemEngRemarks = value;
        } else if (field === 'Development_Efforts__c') {
            this.newLineItemDev = Number(value) || 0;
        } else if (field === 'QA_Efforts__c') {
            this.newLineItemQA = Number(value) || 0;
        } else if (field === 'Documentation_Efforts__c') {
            this.newLineItemDoc = Number(value) || 0;
        } else if (field === 'Other_Efforts__c') {
            this.newLineItemOther = Number(value) || 0;
        } else if (field === 'Rates__c') {
            this.newLineItemRate = Number(value) || 0;
        }
    }

    handleCloseNewLineItemModal() {
        this.resetModalState();
    }

    async handleSaveNewLineItemModal() {
        const prop = this.newLineItemProp;
        if (!this.newLineItemDescription || this.newLineItemDescription.trim() === '') {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Validation Error',
                message: 'Description is required.',
                variant: 'error'
            }));
            return;
        }

        if (this.newLineItemDescription.length > 131072) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Validation Error',
                message: `Description is too long (${this.newLineItemDescription.length}/131072 characters).`,
                variant: 'error'
            }));
            return;
        }

        const effortFields = [this.newLineItemDev, this.newLineItemQA, this.newLineItemDoc, this.newLineItemOther];
        if (effortFields.some(v => Number(v) < 0) || Number(this.newLineItemRate) < 0) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Validation Error',
                message: 'Effort values and Rates cannot be negative.',
                variant: 'error'
            }));
            return;
        }
        const totalEfforts =
            (Number(this.newLineItemDev) || 0) +
            (Number(this.newLineItemQA) || 0) +
            (Number(this.newLineItemDoc) || 0) +
            (Number(this.newLineItemOther) || 0);

        const ts = (this.newLineItemTechRemarks || '').trim();
        const eng = (this.newLineItemEngRemarks || '').trim();
        let combined = '';
        if (ts) combined += 'Tech Sales: ' + ts;
        if (ts && eng) combined += '\n';
        if (eng) combined += 'Eng: ' + eng;

        const itemToSave = {
            Quote__c: this.recordId,
            Proposal__c: prop,
            Description__c: this.newLineItemDescription.trim(),
            Tech_Sales_Remarks__c: ts,
            Engineering_Remarks__c: eng,
            // Remarks__c:               combined,
            Development_Efforts__c: Number(this.newLineItemDev) || 0,
            QA_Efforts__c: Number(this.newLineItemQA) || 0,
            Documentation_Efforts__c: Number(this.newLineItemDoc) || 0,
            Other_Efforts__c: Number(this.newLineItemOther) || 0,
            Total_Efforts__c: totalEfforts,
            Rates__c: this.isEditMode ? (Number(this.newLineItemRate) || null) : null,
            Total__c: 0
        };

        if (this.isEditMode && this.editingRowId) {
            itemToSave.Id = this.editingRowId;
            itemToSave.Total__c = (Number(this.newLineItemRate) || 0) * totalEfforts;
        }
        this.isSavingNewLineItem = true;
        try {
            await saveLineItems({ items: [itemToSave] });
            this.dispatchEvent(new ShowToastEvent({
                title: 'Success',
                message: this.isEditMode ? 'Line item updated successfully.' : 'Line item added successfully.',
                variant: 'success'
            }));
            this.resetModalState();
            await refreshApex(this.wiredResult);
        } catch (error) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Error',
                message: error.body?.message || 'Failed to save line item.',
                variant: 'error'
            }));
        } finally {
            this.isSavingNewLineItem = false;
        }
    }

    handleAddProposal() {
        if (this.hasUnsavedChanges) {
            this.showUnsavedChangesWarning();
            return;
        }
        let max = this.shownProposals.length ? Math.max(...this.shownProposals.map(p => Number(p))) : 0;
        let next = max + 1;
        if (next > 10) {
            this.dispatchEvent(new ShowToastEvent({ title: 'Limit Reached', message: 'Maximum of 10 proposals allowed.', variant: 'warning' }));
            return;
        }
        const nextStr = next.toString();
        if (!this.shownProposals.includes(nextStr)) {
            this.shownProposals = [...this.shownProposals, nextStr].sort((a, b) => Number(a) - Number(b));
            this.dataMap[nextStr] = [];
            this.draftValues[nextStr] = [];
            this.selectedRowsByProp[nextStr] = [];
            this.calculateAllTotals();
        }
    }

    handleRowSelection(event) {
        const prop = event.target.dataset.prop;

        // Existing guard — editing lock
        if (this.isProposalLocked_byEdit(prop)) {
            this.showUnsavedChangesWarning();
            return;
        }

        // ── NEW — Block selection in non-active proposals
        if (this.activeProposal && String(prop) !== String(this.activeProposal)) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Proposal Locked',
                message: `Conversion has already started in Proposal ${this.activeProposal}. ` +
                        `You can only work with items in that proposal until all its quote line items are removed.`,
                variant: 'warning'
            }));
            // Clear any selection attempt visually
            this.selectedRowsByProp[prop] = [];
            this.calculateAllTotals();
            return;
        }
        // ────────────────────────────────────────────────────

        const selectedIds = event.detail.selectedRows.map(r => r.Id);
        const nonConvertedSelectedIds = selectedIds.filter(id => {
            const row = this.dataMap[prop]?.find(item => item.Id === id);
            return row && !row.Converted__c && row.rowClass !== 'grayed-out-row';
        });
        this.selectedRowsByProp[prop] = nonConvertedSelectedIds;

        this.globalSelectedIds.clear();
        Object.values(this.selectedRowsByProp).forEach(propIds => {
            propIds.forEach(id => this.globalSelectedIds.add(id));
        });
        this.calculateAllTotals();
    }

    handleCreateQLIs() {
        if (this.hasUnsavedChanges) {
            this.showUnsavedChangesWarning();
            return;
        }
        if (this.globalSelectedIds.size === 0) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'No Selection',
                message: 'Please select at least one customization line item from any proposal.',
                variant: 'warning'
            }));
            return;
        }
        const realSelectedIds = Array.from(this.globalSelectedIds).filter(id => !id.startsWith('new-'));
        if (realSelectedIds.length === 0) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Invalid Selection',
                message: 'Please select saved customization line items (not unsaved new ones).',
                variant: 'warning'
            }));
            return;
        }
        const proposalsWithSelections = this.shownProposals.filter(prop => {
            const propData = this.dataMap[prop] || [];
            return propData.some(item => realSelectedIds.includes(item.Id));
        });
        if (proposalsWithSelections.length > 1) {
            this.multiProposalSelectedCount = proposalsWithSelections.length;
            this.multiProposalNames = proposalsWithSelections.map(p => `Proposal ${p}`).join(', ');
            this.showMultiProposalWarningModal = true;
            return;
        }
        this.handleConfirmCreateQLIs(realSelectedIds);
    }

    async handleConfirmCreateQLIs(realSelectedIds) {
        console.log('this.hasPermission==>' + this.hasPermission);
        if (this.hasPermission == false) {
            try {
                await createQuoteLineItemsFromCustomizations({
                    customizationIds: realSelectedIds,
                    quoteId: this.recordId
                });
                this.globalSelectedIds.clear();
                Object.keys(this.selectedRowsByProp).forEach(prop => {
                    this.selectedRowsByProp[prop] = [];
                });
                await refreshApex(this.wiredResult);
                this.dispatchEvent(new ShowToastEvent({
                    title: 'Success',
                    message: `Created ${realSelectedIds.length} Quote Line Item(s) using "Customization" product from Pricebook.`,
                    variant: 'success'
                }));
                setTimeout(() => {
                    window.location.reload();
                }, 2000);
            } catch (error) {
                console.error('Error creating QLIs:', error);
                this.dispatchEvent(new ShowToastEvent({
                    title: 'Error',
                    message: error.body ? error.body.message : 'Failed to create Quote Line Items.',
                    variant: 'error'
                }));
            }
        } else {
            try {
                const result = await createRevenueCloudQuoteLineItemsFromCustomizations({
                    customizationIds: realSelectedIds,
                    quoteId: this.recordId
                });
                this.globalSelectedIds.clear();
                Object.keys(this.selectedRowsByProp).forEach(prop => {
                    this.selectedRowsByProp[prop] = [];
                });
                await refreshApex(this.wiredResult);
                if (result.success) {
                    this.dispatchEvent(new ShowToastEvent({
                        title: 'Success',
                        message: result.message || `Created ${realSelectedIds.length} Quote Line Item(s) in Revenue Cloud.`,
                        variant: 'success'
                    }));
                    setTimeout(() => {
                        window.location.reload();
                    }, 2000);
                } else {
                    this.dispatchEvent(new ShowToastEvent({
                        title: 'Error',
                        message: result.errors || 'Failed to create lines',
                        variant: 'error'
                    }));
                }
            } catch (error) {
                console.error('Error creating Revenue Cloud QLIs:', error);
                this.dispatchEvent(new ShowToastEvent({
                    title: 'Error',
                    message: error.body?.message || 'Failed to create Quote Line Items in Revenue Cloud.',
                    variant: 'error'
                }));
            }
        }
    }

    handleCloseMultiProposalWarning() {
        this.showMultiProposalWarningModal = false;
    }

    async handleMergeSelected(event) {
        const prop = event.target.dataset.prop;
        if (this.activeEditingProp !== null && this.activeEditingProp !== prop) {
            this.showUnsavedChangesWarning();
            return;
        }
        const selectedIds = this.selectedRowsByProp[prop] || [];
        if (selectedIds.length < 2) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Warning',
                message: 'Select at least 2 items to merge',
                variant: 'warning'
            }));
            return;
        }
        const groupData = this.dataMap[prop] || [];
        const selectedItems = groupData.filter(i => selectedIds.includes(i.Id));
        if (selectedItems.length === 0) return;
        const totalEfforts = selectedItems.reduce((sum, item) => {
            return sum + (Number(item.Total_Efforts__c) || 0);
        }, 0);
        const totalAmount = selectedItems.reduce((sum, item) => {
            return sum + (Number(item.Total__c) || 0);
        }, 0);
        let newRate = 0;
        if (totalEfforts > 0) {
            newRate = totalAmount / totalEfforts;
            newRate = Math.round(newRate * 100) / 100;
        }
        const merged = {
            Name: 'Merged Line Item',
            Description__c: selectedItems.map(i => i.Description__c).filter(Boolean).join(' | '),
            Remarks__c: selectedItems.map(i => i.Remarks__c).filter(Boolean).join(' | '),

            Development_Efforts__c: selectedItems.reduce((s, i) => s + (Number(i.Development_Efforts__c) || 0), 0),
            QA_Efforts__c: selectedItems.reduce((s, i) => s + (Number(i.QA_Efforts__c) || 0), 0),
            Documentation_Efforts__c: selectedItems.reduce((s, i) => s + (Number(i.Documentation_Efforts__c) || 0), 0),
            Other_Efforts__c: selectedItems.reduce((s, i) => s + (Number(i.Other_Efforts__c) || 0), 0),
            Total_Efforts__c: totalEfforts,
            Rates__c: newRate,
            Total__c: totalAmount,
            Proposal__c: prop,
            Quote__c: this.recordId
        };

        try {
            await saveLineItems({ items: [merged] });
            const realIds = selectedIds.filter(id => !id.startsWith('new-'));
            if (realIds.length > 0) {
                await deleteLineItems({ itemIds: realIds });
            }
            this.selectedRowsByProp[prop] = [];
            this.globalSelectedIds.clear();
            Object.values(this.selectedRowsByProp).forEach(propIds => {
                propIds.forEach(id => this.globalSelectedIds.add(id));
            });
            this.clearEditingState();
            await refreshApex(this.wiredResult);
            this.dispatchEvent(new ShowToastEvent({
                title: 'Success',
                message: `Merged ${selectedItems.length} line items successfully. New Rate: ${newRate}`,
                variant: 'success'
            }));

        } catch (error) {
            console.error('Merge Error:', JSON.stringify(error));
            this.dispatchEvent(new ShowToastEvent({
                title: 'Error',
                message: 'Merge failed. Please try again.',
                variant: 'error'
            }));
        }
    }

    handleRowAction(event) {
        const prop = event.target.dataset.prop;
        if (this.isProposalLocked_byEdit(prop)) {
            this.showUnsavedChangesWarning();
            return;
        }
        const actionName = event.detail.action.name;
        const row = event.detail.row;
        if (actionName === 'edit') {
            this.handleEditRow(prop, row);
        } else if (actionName === 'split') {
            this.handleSplit(prop, row);
        } else if (actionName === 'delete') {
            this.handleDelete(prop, row);
        }
    }

    handleEditRow(prop, row) {
        if (this.activeEditingProp !== null && this.activeEditingProp !== prop) {
            this.showUnsavedChangesWarning();
            return;
        }
        this.isEditMode = true;
        this.editingRowId = row.Id;
        this.newLineItemProp = prop;
        this.newLineItemDescription = row.Description__c || '';
        this.newLineItemTechRemarks = row.Tech_Sales_Remarks__c || '';
        this.newLineItemEngRemarks = row.Engineering_Remarks__c || '';
        this.newLineItemDev = row.Development_Efforts__c || 0;
        this.newLineItemQA = row.QA_Efforts__c || 0;
        this.newLineItemDoc = row.Documentation_Efforts__c || 0;
        this.newLineItemOther = row.Other_Efforts__c || 0;
        // ── NEW: CEO Executive Review — auto-fill Rates from Standard Rate if blank
        if (this.isCEO && this.currentIPQStage === 'Executive Review') {
            this.newLineItemRate = (row.Rates__c != null && row.Rates__c > 0)
                ? row.Rates__c
                : (row.Standard_Rate__c || 0);
        } else {
            this.newLineItemRate = row.Rates__c || 0;
        }

        this.showNewLineItemModal = true;
    }

    async handleSplit(prop, row) {
        const half = v => v != null ? v / 2 : 0;
        const base = {
            Name: (row.Name || 'Customize line item') + ' - Part 1',
            Description__c: (row.Description__c || '') + ' (Part 1)',
            Remarks__c: row.Remarks__c,
            Development_Efforts__c: half(row.Development_Efforts__c),
            QA_Efforts__c: half(row.QA_Efforts__c),
            Documentation_Efforts__c: half(row.Documentation_Efforts__c),
            Other_Efforts__c: half(row.Other_Efforts__c),
            Rates__c: row.Rates__c,
            Proposal__c: prop,
            Quote__c: this.recordId
        };
        const part2 = { ...base };
        part2.Name = (row.Name || 'Customize line item') + ' - Part 2';
        part2.Description__c = (row.Description__c || '') + ' (Part 2)';

        try {
            await saveLineItems({ items: [base, part2] });
            if (row.Id && !row.Id.startsWith('new-')) await deleteLineItems({ itemIds: [row.Id] });
            this.clearEditingState();
            await refreshApex(this.wiredResult);
            this.dispatchEvent(new ShowToastEvent({ title: 'Success', message: 'Split successfully', variant: 'success' }));
        } catch (error) {
            this.dispatchEvent(new ShowToastEvent({ title: 'Error', message: 'Split failed', variant: 'error' }));
        }
    }

    async handleDelete(prop, row) {
        try {
            if (row.Id && !row.Id.startsWith('new-')) {
                await deleteLineItems({ itemIds: [row.Id] });
            } else {
                const groupData = this.dataMap[prop];
                this.dataMap[prop] = groupData.filter(item => item.Id !== row.Id);
                this.calculateAllTotals();
            }
            this.globalSelectedIds.clear();
            Object.values(this.selectedRowsByProp).forEach(propIds => {
                propIds.forEach(id => this.globalSelectedIds.add(id));
            });

            // Re-evaluate editing state: if the deleted row was the only new row,and there are no remaining new rows in this proposal, clear the lock.
            const remainingNewRows = (this.dataMap[prop] || []).filter(item => item.Id && item.Id.startsWith('new-'));
            const remainingDrafts = (this.draftValues[prop] || []);
            if (remainingNewRows.length === 0 && remainingDrafts.length === 0) {
                if (this.activeEditingProp === prop) {
                    this.clearEditingState();
                }
            }
            await refreshApex(this.wiredResult);
            const remainingItemsInProp = this.dataMap[prop] || [];
            if (remainingItemsInProp.length === 0) {
                this.shownProposals = this.shownProposals.filter(p => p !== prop);
                delete this.dataMap[prop];
                delete this.draftValues[prop];
                delete this.selectedRowsByProp[prop];
                if (this.activeEditingProp === prop) {
                    this.clearEditingState();
                }
                this.calculateAllTotals();
                const renumberMap = this.computeProposalRenumberMap(this.shownProposals);
                if (Object.keys(renumberMap).length > 0) {
                    await renumberProposals({
                        quoteId: this.recordId,
                        proposalRenumberMap: renumberMap
                    });
                    const newDataMap = {};
                    const newDraftValues = {};
                    const newSelectedRows = {};

                    this.shownProposals = this.shownProposals.map(oldProp => {
                        const newProp = renumberMap[oldProp] || oldProp;
                        newDataMap[newProp] = (this.dataMap[oldProp] || []).map(item => ({
                            ...item,
                            Proposal__c: newProp
                        }));
                        newDraftValues[newProp] = this.draftValues[oldProp] || [];
                        newSelectedRows[newProp] = this.selectedRowsByProp[oldProp] || [];
                        return newProp;
                    });

                    this.dataMap = newDataMap;
                    this.draftValues = newDraftValues;
                    this.selectedRowsByProp = newSelectedRows;
                    this.calculateAllTotals();
                }
            }

            this.dispatchEvent(new ShowToastEvent({
                title: 'Success',
                message: 'Row deleted successfully',
                variant: 'success'
            }));

        } catch (error) {
            console.error('Delete error:', JSON.stringify(error));
            this.dispatchEvent(new ShowToastEvent({
                title: 'Error',
                message: error.body?.message || 'Delete failed',
                variant: 'error'
            }));
        }
    }

    computeProposalRenumberMap(currentProposals) {
        // Sort numerically
        const sorted = [...currentProposals].sort((a, b) => Number(a) - Number(b));
        const renumberMap = {};
        sorted.forEach((prop, index) => {
            const expectedNumber = String(index + 1);
            if (prop !== expectedNumber) {
                renumberMap[prop] = expectedNumber;
            }
        });
        return renumberMap;
    }

    async handleSendToTechnicalSales() {
        if (this.hasUnsavedChanges) {
            this.showUnsavedChangesWarning();
            return;
        }
        if (this.isCEOInExecutiveReview) {
            let missingRatesItems = [];
            Object.values(this.dataMap).forEach(proposalItems => {
                proposalItems.forEach(item => {
                    const rate = Number(item.Rates__c);
                    if (!rate || rate <= 0) {
                        const desc = item.Description__c
                            ? item.Description__c.substring(0, 40) + (item.Description__c.length > 40 ? '...' : '')
                            : 'Unnamed item';

                        missingRatesItems.push(`• ${desc} (Proposal ${item.Proposal__c || '?'})`);
                    }
                });
            });

            if (missingRatesItems.length > 0) {
                const msg =
                    'Cannot send to Technical Sales:\n\n' +
                    'The following line items are missing valid Rates (per day):\n' +
                    missingRatesItems.join('\n') +
                    '\n\nPlease fill Rates for all items before proceeding.';

                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'Missing Rates',
                        message: msg,
                        variant: 'error'
                    })
                );
                return;
            }
        }
        try {
            await sendToTechnicalSales({ quoteId: this.recordId });
            await refreshApex(this.stageWireResult);
            this.showStageSuccessToast(this.currentIPQStage);
            setTimeout(() => {
                window.location.reload();
            }, 2000);
        } catch (error) {
            this.dispatchEvent(new ShowToastEvent({ title: 'Error', message: 'Failed to send', variant: 'error' }));
        }
    }

    handleFinalizeAndSendToSales() {
        if (this.hasUnsavedChanges) {
            this.showUnsavedChangesWarning();
            return;
        }
        if (this.currentIPQStage !== 'Proposal Finalization') {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Invalid Stage',
                message: `Action only allowed in "Proposal Finalization" stage.\nCurrent: ${this.currentIPQStage || 'Unknown'}`,
                variant: 'error'
            }));
            return;
        }

        // ===================== BUILD PROPOSAL LIST WITH LINE ITEMS =====================
        const proposalMap = new Map();

        // Group line items by proposal
        if (this.lineItemsData && this.lineItemsData.length > 0) {
            this.lineItemsData.forEach(item => {
                const proposal = item.Proposal__c;
                if (!proposalMap.has(proposal)) {
                    proposalMap.set(proposal, {
                        proposalNumber: proposal,
                        label: `Proposal ${proposal}`,
                        lineItems: [],
                        timeline: item.Timeline__c || '',
                        additionalLicense: item.Additional_License__c || '',
                        onsiteVisit: item.Onsite_Visit__c === true,
                        remoteConfig: item.Remote_Config__c === true,
                        notes: item.Notes__c || ''
                    });
                }
                proposalMap.get(proposal).lineItems.push(item);
            });
        }

        this.proposalFinalizationData = Array.from(proposalMap.values());
        if (this.proposalFinalizationData.length > 0) {
            this.activeProposalSection = [this.proposalFinalizationData[0].proposalNumber];
        }
        this.showProposalFinalizationModal = true;
    }

    updateProposalField(proposalNumber, field, value) {
        this.proposalFinalizationData = this.proposalFinalizationData.map(p => {
            if (p.proposalNumber === proposalNumber) {
                return { ...p, [field]: value };
            }
            return p;
        });
    }

    handleTimelineChange(event) {
        this.updateProposalField(
            event.target.dataset.proposal,
            'timeline',
            event.target.value
        );
    }

    handleAdditionalLicenseChange(event) {
        this.updateProposalField(
            event.target.dataset.proposal,
            'additionalLicense',
            event.target.value
        );
    }

    handleOnsiteVisitChange(event) {
        this.updateProposalField(
            event.target.dataset.proposal,
            'onsiteVisit',
            event.target.checked
        );
    }

    handleRemoteConfigChange(event) {
        this.updateProposalField(
            event.target.dataset.proposal,
            'remoteConfig',
            event.target.checked
        );
    }

    handleNotesChange(event) {
        this.updateProposalField(
            event.target.dataset.proposal,
            'notes',
            event.target.value
        );
    }



    handleCloseFinalizationModal() {
        this.showProposalFinalizationModal = false;
        this.proposalFinalizationData = [];
    }

    async handleSubmitFinalization() {
        let isValid = true;
        const errorsByProposal = {};
        const inputs = this.template.querySelectorAll('lightning-input, lightning-textarea');
        console.log('Validating inputs:', inputs);
        inputs.forEach(input => {
            if (input.required && !input.reportValidity()) {
                isValid = false;
                const proposalNum = input.dataset.proposal;
                if (!errorsByProposal[proposalNum]) {
                    errorsByProposal[proposalNum] = [];
                }
                const label = input.label || 'Field';
                errorsByProposal[proposalNum].push(`${label} is required`);
            }
        });
        console.log('this.proposalFinalizationData==>' + JSON.stringify(this.proposalFinalizationData));
        this.proposalFinalizationData.forEach(proposal => {
            const proposalNum = proposal.proposalNumber;
            if (!errorsByProposal[proposalNum]) {
                errorsByProposal[proposalNum] = [];
            }
            if (!proposal.timeline || proposal.timeline.trim() === '') {
                isValid = false;
                errorsByProposal[proposalNum].push('Timeline is required');
            }
            if (!proposal.additionalLicense || proposal.additionalLicense.trim() === '') {
                isValid = false;
                errorsByProposal[proposalNum].push('Additional License is required');
            }
            if (!proposal.notes || proposal.notes.trim() === '') {
                isValid = false;
                errorsByProposal[proposalNum].push('Notes is required');
            }
        });

        if (!isValid) {
            let message = '';
            for (const prop in errorsByProposal) {
                message += `Proposal ${prop}:\n`;
                message += errorsByProposal[prop].map(err => `  ${err}`).join('\n') + '\n';
            }
            this.dispatchEvent(new ShowToastEvent({
                title: 'Validation Error',
                message: message.trim(),
                variant: 'error'
            }));
            return;
        }

        try {
            const finalizationDataList = this.proposalFinalizationData.map(proposal => ({
                proposalNumber: proposal.proposalNumber,
                lineItemIds: proposal.lineItems.map(item => item.Id),
                timeline: proposal.timeline,
                additionalLicense: proposal.additionalLicense,
                onsiteVisit: proposal.onsiteVisit,
                remoteConfig: proposal.remoteConfig,
                notes: proposal.notes
            }));
            await saveFinalizationData({
                quoteId: this.recordId,
                finalizationDataJSON: JSON.stringify(finalizationDataList)
            });

            // Close modal
            this.showProposalFinalizationModal = false;
            notifyRecordUpdateAvailable([{ recordId: this.recordId }]);
            await refreshApex(this.wiredLineItemsResult);
            await refreshApex(this.wiredResult);
            await refreshApex(this.stageWireResult);
            this.showStageSuccessToast(this.currentIPQStage);
            setTimeout(() => {
                window.location.reload();
            }, 2000);

        } catch (error) {
            console.error('Error in handleSubmitFinalization:', error);
            this.dispatchEvent(new ShowToastEvent({
                title: 'Error',
                message: error.body?.message || 'Failed to finalize and send to Sales',
                variant: 'error'
            }));
        }
    }

    prepareProposalDetailsData() {
        // Don't run until BOTH wires have resolved
        if (!this.currentIPQStage || !this.lineItemsData) {
            return;
        }

        if (!this.lineItemsData || this.lineItemsData.length === 0) {
            this.proposalDetailsData = [];
            this.showProposalDetails = false;
            return;
        }

        const proposalMap = new Map();

        this.lineItemsData.forEach(item => {
            const proposalNum = item.Proposal__c;
            if (!proposalNum) return;
            if (!proposalMap.has(proposalNum)) {
                const timeline = item.Timeline__c || '—';
                const additionalLicense = item.Additional_License__c || '—';
                const onsiteVisit = item.Onsite_Visit__c === true;
                const remoteConfig = item.Remote_Config__c === true;
                const notes = item.Notes__c || '';
                const timelineLines = timeline.split('\n');
                const additionalLicenseLines = additionalLicense.split('\n');
                const notesLines = notes ? notes.split('\n') : [];

                proposalMap.set(proposalNum, {
                    proposalNumber: proposalNum,
                    label: `Proposal ${proposalNum}`,
                    timeline,
                    additionalLicense,
                    onsiteVisit,
                    remoteConfig,
                    onsiteVisitDisplay: onsiteVisit ? 'Yes' : 'No',
                    remoteConfigDisplay: remoteConfig ? 'Yes' : 'No',
                    notes,
                    timelineFirstLine: timelineLines[0] || timeline,
                    additionalLicenseFirstLine: additionalLicenseLines[0] || additionalLicense,
                    notesFirstLine: notesLines[0] || notes,
                    timelineLineCount: timelineLines.length,
                    additionalLicenseLineCount: additionalLicenseLines.length,
                    notesLineCount: notesLines.length,
                    timelineIsMultiline: timelineLines.length > 1,
                    additionalLicenseIsMultiline: additionalLicenseLines.length > 1,
                    notesIsMultiline: notesLines.length > 1,
                    showPopover: false,
                    timelineShowTooltip: false,
                    additionalLicenseShowTooltip: false,
                    notesShowTooltip: false,
                    popoverTitle: '',
                    popoverText: ''
                });
            }
        });

        this.proposalDetailsData = Array.from(proposalMap.values())
            .sort((a, b) => Number(a.proposalNumber) - Number(b.proposalNumber));

        if (this.proposalDetailsData.length > 0) {
            this.activeDetailsSection = this.proposalDetailsData.map(p => p.proposalNumber); // open all
        }

        // Re-evaluate the visibility flag every time data is ready.
        this.showProposalDetails = (this.currentIPQStage === 'Proposal Sent')
            && this.proposalDetailsData.length > 0;

        this.calculateAllTotals();
    }

    // ── CHIP HOVER — show tooltip ──
    handleChipHover(event) {
        const prop = event.currentTarget.dataset.prop;
        const field = event.currentTarget.dataset.field;

        const tooltipFieldMap = {
            timeline: 'timelineShowTooltip',
            additionalLicense: 'additionalLicenseShowTooltip',
            notes: 'notesShowTooltip'
        };
        const key = tooltipFieldMap[field];
        if (!key) return;

        this.proposalDetailsData = this.proposalDetailsData.map(p => {
            if (String(p.proposalNumber) === String(prop)) {
                return { ...p, [key]: true };
            }
            return p;
        });
        this.calculateAllTotals();
    }

    // ── CHIP LEAVE — hide tooltip ──
    handleChipLeave(event) {
        const prop = event.currentTarget.dataset.prop;
        const field = event.currentTarget.dataset.field;

        const tooltipFieldMap = {
            timeline: 'timelineShowTooltip',
            additionalLicense: 'additionalLicenseShowTooltip',
            notes: 'notesShowTooltip'
        };
        const key = tooltipFieldMap[field];
        if (!key) return;

        this.proposalDetailsData = this.proposalDetailsData.map(p => {
            if (String(p.proposalNumber) === String(prop)) {
                return { ...p, [key]: false };
            }
            return p;
        });
        this.calculateAllTotals();
    }

    // ── CHIP CLICK — open popover ──
    handleChipClick(event) {
        const prop = event.currentTarget.dataset.prop;
        const field = event.currentTarget.dataset.field;

        const titleMap = {
            timeline: 'Timeline',
            additionalLicense: 'Additional License',
            notes: 'Notes'
        };
        const textMap = {
            timeline: 'timeline',
            additionalLicense: 'additionalLicense',
            notes: 'notes'
        };

        this.proposalDetailsData = this.proposalDetailsData.map(p => {
            if (String(p.proposalNumber) === String(prop)) {
                return {
                    ...p,
                    showPopover: true,
                    popoverTitle: titleMap[field] || field,
                    popoverText: p[textMap[field]] || '',
                    // hide tooltip when popover opens
                    timelineShowTooltip: false,
                    additionalLicenseShowTooltip: false,
                    notesShowTooltip: false
                };
            }
            return p;
        });
        this.calculateAllTotals();
    }

    // ── CLOSE POPOVER ──
    handleClosePopover(event) {
        event.stopPropagation();
        this.proposalDetailsData = this.proposalDetailsData.map(p => ({
            ...p,
            showPopover: false,
            popoverTitle: '',
            popoverText: ''
        }));
        this.calculateAllTotals();
    }
    handleOpenSendBackModal() {
        if (this.hasUnsavedChanges) {
            this.showUnsavedChangesWarning();
            return;
        }
        this.showSendBackModal = true;
        this.ceoComment = '';
    }

    handleCommentChange(event) {
        this.ceoComment = event.detail.value;
    }

    handleCloseModal() {
        this.showSendBackModal = false;
    }

    async handleSendBack() {
        if (!this.ceoComment || this.ceoComment.trim() === '') {
            this.dispatchEvent(new ShowToastEvent({ title: 'Error', message: 'CEO Comment is mandatory', variant: 'error' }));
            return;
        }
        try {
            await sendBackToEngineering({ quoteId: this.recordId, ceoComment: this.ceoComment });
            await refreshApex(this.stageWireResult);
            this.showStageSuccessToast(this.currentIPQStage);
            this.showSendBackModal = false;
            this.ceoComment = '';
            await refreshApex(this.wiredResult);
            setTimeout(() => {
                window.location.reload();
            }, 2000);
        } catch (error) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Error',
                message: error.body?.message || 'Failed to send back',
                variant: 'error'
            }));
        }
    }
    handleSendToEngineering() {
        if (this.hasUnsavedChanges) {
            this.showUnsavedChangesWarning();
            return;
        }
        if (this.hasNoLineItems) {
            this.dispatchEvent(new ShowToastEvent({
                title: "Cannot proceed",
                message: "Please add at least one customization line item before sending to Engineering.",
                variant: "warning"
            }));
            return;
        }
        this.showSendToEngModal = true;
    }

    async handleSendToEngineeringCloseModal() {
        this.showSendToEngModal = false;
        notifyRecordUpdateAvailable([{ recordId: this.recordId }]);
        await refreshApex(this.stageWireResult);
    }

    handleIPQReject() {
        if (this.hasUnsavedChanges) {
            this.showUnsavedChangesWarning();
            return;
        }
        this.showIPQRejectModal = true;
    }

    handleIPQRejectCloseModal() {
        this.showIPQRejectModal = false;
    }

    handleBypassToCEO() {
        if (this.hasUnsavedChanges) {
            this.showUnsavedChangesWarning();
            return;
        }
        this.showBypassToCEOModal = true;
    }

    async handleBypassCEOCloseModal() {
        this.showBypassToCEOModal = false;
        await refreshApex(this.stageWireResult);
    }

    handleSubmitToCEO() {
        if (this.hasUnsavedChanges) {
            this.showUnsavedChangesWarning();
            return;
        }
        if (!this.isEngineeringEstimationStage) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Invalid Stage',
                message: 'This action is only available in Engineering Estimation stage',
                variant: 'error'
            }));
            return;
        }

        const allItems = Object.values(this.dataMap).flat();
        if (allItems.length === 0) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'No Line Items',
                message: 'Please add at least one line item before submitting to CEO.',
                variant: 'error'
            }));
            return;
        }
        const itemsWithMissingEffort = allItems.filter(item => {
            const dev = Number(item.Development_Efforts__c) || 0;
            const qa = Number(item.QA_Efforts__c) || 0;
            const doc = Number(item.Documentation_Efforts__c) || 0;
            const other = Number(item.Other_Efforts__c) || 0;

            return (dev + qa + doc + other) === 0;
        });

        if (itemsWithMissingEffort.length > 0) {
            const count = itemsWithMissingEffort.length;
            const itemText = count === 1 ? 'item has' : 'items have';

            this.dispatchEvent(new ShowToastEvent({
                title: 'Missing Effort Estimates',
                message: `${count} line ${itemText} zero total effort. Please fill effort values for all items.`,
                variant: 'error',
                mode: 'sticky'
            }));
            return;
        }
        this.showSubmitToCEOModal = true;
    }
    handleSubmitToCEOCloseModal() {
        this.showSubmitToCEOModal = false;
    }

    async handleSubmitToCEOWithComment(event) {
        const enteredComment = event.detail.comment || '';
        if (!enteredComment || enteredComment.trim() === '') {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Validation Error',
                message: 'Comment is mandatory when submitting to CEO.',
                variant: 'error'
            }));
            return;
        }

        try {
            await processSubmit({
                quoteId: this.recordId,
                engineeringComment: enteredComment   // ← Pass comment here
            });
            await refreshApex(this.stageWireResult);
            this.showStageSuccessToast(this.currentIPQStage);
            this.showSubmitToCEOModal = false;
            notifyRecordUpdateAvailable([{ recordId: this.recordId }]);
            setTimeout(() => {
                window.location.reload();
            }, 1200);

        } catch (error) {
            console.error(error);
            this.dispatchEvent(new ShowToastEvent({
                title: 'Error',
                message: error.body?.message || 'Failed to submit to CEO',
                variant: 'error'
            }));
        }
    }

    showStageSuccessToast(stageName) {
        this.dispatchEvent(
            new ShowToastEvent({
                title: 'Success',
                message: `Stage changed successfully: ${stageName}`,
                variant: 'success'
            })
        );
    }

    resetModalState() {
        this.showNewLineItemModal = false;
        this.isEditMode = false;
        this.editingRowId = null;
        this.newLineItemProp = null;
        this.newLineItemDescription = '';
        this.newLineItemTechRemarks = '';
        this.newLineItemEngRemarks = '';
        this.newLineItemDev = 0;
        this.newLineItemQA = 0;
        this.newLineItemDoc = 0;
        this.newLineItemOther = 0;
        this.newLineItemRate = 0;
    }

    renderedCallback() {
        if (this.stylesApplied) return;
        if (this.proposalGroups && this.proposalGroups.length > 0) {
            const datatables = this.template.querySelectorAll('lightning-datatable');

            if (datatables.length > 0) {
                datatables.forEach(datatable => {
                    const headers = datatable.querySelectorAll('.slds-truncate');
                    headers.forEach(header => {
                        header.style.whiteSpace = 'pre-line';
                        header.style.wordBreak = 'break-word';
                        header.style.hyphens = 'auto';
                        header.style.overflow = 'visible';
                        header.style.textOverflow = 'clip';
                        header.style.lineHeight = '1.25';
                        header.style.textAlign = 'center';
                        header.style.fontSize = '12.8px';
                        header.style.fontWeight = '500';
                        header.style.color = '#334155';
                        header.style.maxWidth = '100%';
                        header.style.display = 'inline-block';
                    });
                });
            }
        }
        const STYLE_ID = 'custom-datatable-styles';
        if (!document.getElementById(STYLE_ID)) {
            const style = document.createElement('style');
            style.id = STYLE_ID;
            style.textContent = `
            /* ============================================= */
            /* DATATABLE FULL WIDTH FORCE */
            /* ============================================= */
            .datatable-wrapper .slds-table {
                table-layout: fixed !important;
                min-width: 100% !important;
                width: auto !important;
            }

            /* ============================================= */
            /* HEADER STYLING - Apply ONLY to data table headers */
            /* ============================================= */
            .datatable-wrapper .slds-table thead .slds-truncate {
                white-space: pre-line !important;
                word-break: break-word !important;
                hyphens: auto !important;
                overflow: visible !important;
                text-overflow: clip !important;
                line-height: 1.25 !important;
                text-align: center !important;
                font-size: 12.8px !important;
                font-weight: 500 !important;
                color: #334155 !important;
                max-width: 100% !important;
                display: block !important;
            }
            .datatable-wrapper td .slds-truncate {
                white-space: pre-wrap !important;
                word-break: break-word !important;
                overflow: hidden !important;
                text-overflow: ellipsis !important;
            }
            .slds-popover__body input[type="text"],
            .slds-popover__body textarea {
                min-width: 320px !important;
                min-height: 80px !important;
                white-space: pre-wrap !important;
            }
            /* Header height fix */
            .datatable-wrapper .slds-table_header-fixed thead tr {
                height: 30px !important;
            }

            .datatable-wrapper .slds-th__action {
                min-height: 55px !important;
                align-items: center !important;
            }

            /* ============================================= */
            /* GRAY-OUT CONVERTED ROWS */
            /* ============================================= */
            .slds-table tbody tr.grayed-out-row {
                opacity: 0.5 !important;
                background-color: #f3f4f6 !important;
                pointer-events: none !important;
            }

            .slds-table tbody tr.grayed-out-row td {
                color: #6b7280 !important;
                background-color: #f3f4f6 !important;
            }

            .slds-table tbody tr.grayed-out-row:hover {
                background-color: #e5e7eb !important;
                opacity: 0.6 !important;
            }

            /* Extra safety for td level class */
            .slds-table td.grayed-out-row,
            .slds-table tr:has(td.grayed-out-row) {
                opacity: 0.5 !important;
                background-color: #f3f4f6 !important;
            }

            .slds-table td.grayed-out-row {
                color: #6b7280 !important;
            }

            /* ============================================= */
            /* LOCKED PROPOSAL OVERLAY */
            /* ============================================= */
            .proposal-section--locked {
                position: relative;
                pointer-events: none;
                opacity: 0.45;
            }

            .proposal-section--locked::after {
                content: 'Save or cancel changes in the other proposal first';
                position: absolute;
                inset: 0;
                display: flex;
                align-items: center;
                justify-content: center;
                background: rgba(255, 255, 255, 0.55);
                font-size: 13px;
                font-weight: 600;
                color: #64748b;
                pointer-events: none;
                z-index: 10;
                border-radius: 6px;
            }

                /* ================================================
   PROPOSAL FINALIZATION ACCORDION
   ================================================ */

            .proposal-accordion {
                calc(60vh - 350px) !important;
                overflow-y: auto;
            }

            .proposal-accordion .slds-accordion__section {
                border: 1px solid #d8dde6;
                border-radius: 4px;
                margin-bottom: 0.75rem;
            }

            .proposal-accordion .slds-accordion__summary {
                background-color: #f3f3f3;
                font-weight: 600;
            }

            .proposal-accordion .slds-accordion__summary:hover {
                background-color: #e5e5e5;
            }

            .proposal-accordion .slds-accordion__content {
                padding: 1rem;
            }
        `;

            document.head.appendChild(style);
        }
        this.stylesApplied = true;
        this.isLoaded = true;
    }
}