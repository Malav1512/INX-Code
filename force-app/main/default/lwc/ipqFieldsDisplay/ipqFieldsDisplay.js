import getIPQFields from '@salesforce/apex/IPQFieldConfigController.getIPQFields';
import { NavigationMixin } from 'lightning/navigation';
import { LightningElement, api, wire } from 'lwc';

export default class IpqFieldsDisplay extends NavigationMixin(LightningElement) {
    @api recordId;

    fields = [];
    fieldRows = [];
    isLoading = true;
    isVisible = false;
    // DEPENDENCY_CONFIG = {
    //     'Application__c': [
    //         {
    //             field: 'Smart_Home_Contoller__c',
    //             showWhen: ['Smart Home Automation']
    //         },
    //         {
    //             field: 'ACP_Integration_IXM_Link_required__c',
    //             showWhen: [
    //                 'Access Control',
    //                 'Time Attendance + Access Control',
    //                 'Integration with Panel'
    //             ]
    //         }
    //     ],
    //     'ACP_Integration_IXM_Link_required__c': [
    //         {
    //             field: 'ACP_Name__c',
    //             showWhen: ['Yes']
    //         },
    //         {
    //             field: 'Specify_Exact_Panel_Details_model__c',
    //             showWhen: ['Yes']
    //         }
    //     ],
    //     'Customization_Opportunity__c': [
    //         {
    //             field: 'Brief_the_customization_requirement__c',
    //             showWhen: ['Yes'] // show if any value present
    //         }
    //     ],

    //     'Type_of_Installation__c': [
    //         {
    //             field: 'Issues_in_current_system__c',
    //             showWhen: ['Replacement of existing system']
    //         }
    //     ],

    //     'Competitors_Involved__c': [
    //         {
    //             field: 'Competitor_Name__c',
    //             showWhen: ['Yes']
    //         },
    //         {
    //             field: 'Any_advantages_with_competitor__c',
    //             showWhen: ['Yes']
    //         },
    //         {
    //             field: 'Existing_fingerprint_DB_templates_avail__c',
    //             showWhen: ['Yes']
    //         }
    //     ],
    //     'Existing_fingerprint_DB_templates_avail__c': [
    //         {
    //             field: 'Fingerprint_template_format__c',
    //             showWhen: ['Yes'],
    //             hideIfEmpty: true
    //         }
    //     ],
    // independentFields: [
    //     {
    //         field: 'Customer_Budget_Price_Expectation_USD__c',
    //         hideIfEmpty: true
    //     },
    //     {
    //         field: 'Project_Estimated_Close_Date__c',
    //         hideIfEmpty: true
    //     },
    //     {
    //         field: 'No_of_Mobile_APP_licenses__c',
    //         hideIfEmpty: true
    //     },
    //     {
    //         field: 'Authentication_Requirement__c',
    //         hideIfEmpty: true
    //     }
    // ]
    // };

    @wire(getIPQFields, { recordId: '$recordId' })
    wiredFields({ error, data }) {
        this.isLoading = false;

        if (data) {
            this.isVisible = data.isVisible;
            let processedFields = (data.fields || []).map(field => this.processField(field));
            processedFields = this.applyFieldDependencies(processedFields);
            this.fields = processedFields;
            this.fieldRows = this.groupFieldsInRows(processedFields);
        } else if (error) {
            console.error('Error:', error);
            this.isVisible = false;
            this.fields = [];
            this.fieldRows = [];
        }
    }

    /**
     * Group fields into rows (2 fields per row)
     */
    groupFieldsInRows(fields) {
        const rows = [];
        for (let i = 0; i < fields.length; i += 2) {
            rows.push({
                key: 'row-' + i,
                left: fields[i] || null,
                right: fields[i + 1] || null
            });
        }
        return rows;
    }

    /**
     * Process each field to add display flags and formatting
     */
    processField(field) {
        const processed = { ...field };
        const datatype = (field.datatype || 'text').toLowerCase();

        // Determine field type flags
        processed.isLookup = ['lookup', 'reference', 'user'].includes(datatype);
        processed.isBoolean = ['boolean', 'checkbox'].includes(datatype);
        processed.isText = !processed.isLookup && !processed.isBoolean;

        // For lookup fields, build the record URL
        if (processed.isLookup && field.recordId) {
            processed.recordUrl = '/' + field.recordId;
        }

        // For boolean fields, set icon and class
        if (processed.isBoolean) {
            const isTrue = field.value === 'Yes' || field.value === true || field.value === 'true';
            processed.booleanIcon = isTrue ? 'utility:check' : 'utility:close';
            processed.booleanClass = isTrue ? 'slds-icon-text-success' : 'slds-icon-text-error';
        }

        return processed;
    }

    get hasFields() {
        return this.fields && this.fields.length > 0;
    }
    applyFieldDependencies(fields) {
        const visibleFields = [];

        fields.forEach(field => {
            const value = field.value;

            let isEmpty = false;
            if (value === null || value === undefined) {
                isEmpty = true;
            } 
            else if (typeof value === 'string' && value.trim() === '') {
                isEmpty = true;
            } 
            else if (Array.isArray(value) && value.length === 0) {
                isEmpty = true; // for multi-select picklist
            }

            // Show only non-empty fields
            if (!isEmpty) {
                visibleFields.push(field);
            }
        });

        return visibleFields;
    }
    // applyFieldDependencies(fields) {
    //     const fieldMap = {};
    //     const visibleFields = [];

    //     fields.forEach(f => {
    //         fieldMap[f.apiName] = f;
    //     });

    //     fields.forEach(field => {
    //         let hideField = false;

    //         Object.keys(this.DEPENDENCY_CONFIG).forEach(parentLabel => {
    //             if (parentLabel === 'independentFields') {
    //                 return;
    //             }
    //             const parentField = fieldMap[parentLabel];
    //             const dependencies = this.DEPENDENCY_CONFIG[parentLabel];
                
    //             if (!parentField) return;

    //             dependencies.forEach(dep => {
    //                 if (dep.field === field.apiName) {

    //                     const parentValue = parentField.value.trim();
    //                     if (!dep.showWhen.includes(parentValue)) {
    //                         hideField = true;
    //                     }
    //                     if (dep.hideIfEmpty) {
    //                     const fieldValue = field.value;
    //                     if (fieldValue == null || fieldValue === '') {
    //                         hideField = true;
    //                     }
    //                 }
    //                 }
    //             });

    //         });
    //          this.DEPENDENCY_CONFIG.independentFields?.forEach(dep => {
    //             if (dep.field === field.apiName) {
    //                 if (dep.hideIfEmpty) {
    //                     const fieldValue = field.value;
    //                     if (fieldValue == null || fieldValue === '') {
    //                         hideField = true;
    //                     }
    //                 }
    //             }
    //         });
    //         if (!hideField) {
    //             visibleFields.push(field);
    //         }
    //     });

    //     return visibleFields;
    // }
}