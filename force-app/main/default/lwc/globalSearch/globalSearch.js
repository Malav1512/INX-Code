import { LightningElement, api, track } from 'lwc';

export default class GlobalSearch extends LightningElement {
    @api searchKey = 'Titan';
    @track totalResults = 12;

    @track customerResults = [
        { id: 1, name: 'Cosmos Enterprise', location: 'Toronto, Canada', servers: 2 },
        { id: 2, name: 'Titan Global Solutions', location: 'Dubai, UAE', servers: 5 },
        { id: 3, name: 'Apex Titan Labs', location: 'Mumbai, India', servers: 1 }
    ];

    @track ticketResults = [
        { id: 1, caseNo: 'CS-00912', subject: 'Titan FV5 License issue', status: 'Working', priority: 'High' },
        { id: 2, caseNo: 'CS-00845', subject: 'Inquiry regarding Titan installation', status: 'New', priority: 'Medium' }
    ];

    @track kbResults = [
        { id: 1, title: 'Optimizing Titan FV5 for Dark Environments', snippet: 'Best practices for setting up Titan sensors in challenging lighting conditions...' },
        { id: 2, title: 'Common Machine Key errors in Titan Series', snippet: 'Troubleshooting guide for machine key mismatch errors during activation...' }
    ];
}
