import { LightningElement, wire, api, track } from 'lwc'; // Added track
import getSalesTargets from '@salesforce/apex/SalesTargetController.getSalesTargets';
import { refreshApex } from '@salesforce/apex';

export default class SalesTargetTable extends LightningElement {
    @api year = '2026'; // Default year, can be exposed to be set by parent component or flow

    @track showForm = false; // Controls visibility of child form

    salesTargets; // Holds the wired result for refreshing

    connectedCallback() {
        console.log('=== SalesTargetTable Component Connected ===');
        console.log('Year parameter:', this.year);
    }

    @wire(getSalesTargets, { year: '$year' })
    wiredSalesTargets(result) {
        console.log('=== Wire Service Called ===');
        console.log('Year being passed to Apex:', this.year);

        this.salesTargets = result; // Store the entire result for refreshApex

        if (result.data) {
            console.log('✅ SUCCESS: Data received from Apex');
            console.log('Number of records:', result.data.length);
            console.log('Data:', JSON.stringify(result.data, null, 2));
        } else if (result.error) {
            console.error('❌ ERROR: Failed to retrieve sales targets');
            console.error('Error details:', JSON.stringify(result.error, null, 2));

            // Log more detailed error information
            if (result.error.body) {
                console.error('Error body:', result.error.body);
                if (result.error.body.message) {
                    console.error('Error message:', result.error.body.message);
                }
                if (result.error.body.stackTrace) {
                    console.error('Stack trace:', result.error.body.stackTrace);
                }
            }
        } else {
            console.log('⏳ Wire service waiting...');
        }
    }

    handleAddTarget() {
        this.showForm = true;
    }

    handleClose() {
        this.showForm = false;
    }

    handleSave() {
        this.showForm = false;
        // Refresh the table data
        return refreshApex(this.salesTargets);
    }

    // Getter to process sales targets into individual rows with unique keys
    get processedTargets() {
        if (!this.salesTargets || !this.salesTargets.data) {
            return [];
        }

        const rows = [];
        this.salesTargets.data.forEach((target) => {
            const userName = target.Sales_Reps__r ? target.Sales_Reps__r.Name : 'Unknown';

            // Q1 Row
            rows.push({
                key: `${target.Id}-Q1`,
                showUserCell: true,
                userName: userName,
                quarter: 'Q1',
                target: target.Quarter_1__c,
                achievement: target.Q1_Achievement__c
            });

            // Q2 Row
            rows.push({
                key: `${target.Id}-Q2`,
                showUserCell: false,
                quarter: 'Q2',
                target: target.Quarter_2__c,
                achievement: target.Q2_Achievement__c
            });

            // Q3 Row
            rows.push({
                key: `${target.Id}-Q3`,
                showUserCell: false,
                quarter: 'Q3',
                target: target.Quarter_3__c,
                achievement: target.Q3_Achievement__c
            });

            // Q4 Row
            rows.push({
                key: `${target.Id}-Q4`,
                showUserCell: false,
                quarter: 'Q4',
                target: target.Quarter_4__c,
                achievement: target.Q4_Achievement__c
            });

            // Annual Row
            rows.push({
                key: `${target.Id}-Annual`,
                showUserCell: false,
                quarter: 'Annual',
                target: target.Annual_Target__c,
                achievement: target.Annual_Achieved__c,
                rowClass: 'annual-row'
            });
        });

        return rows;
    }
}