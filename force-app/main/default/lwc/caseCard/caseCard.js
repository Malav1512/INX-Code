import { LightningElement, api } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';

export default class CaseCard extends NavigationMixin(LightningElement) {
    @api caseData = {
        id: 'MOCK_CASE_DETAIL',
        caseNumber: 'CASE-001',
        priority: 'High',
        status: 'In Progress',
        slaStatus: 'On Track',
        subject: 'Device connectivity issues on production floor',
        customer: 'TechCorp Industries',
        server: 'SERVER-001',
        category: 'Technical',
        assigned: 'James Wilson',
        createdDate: '2026-05-01',
        slaTime: '18 hours'
    };

    get priorityClass() {
        const p = this.caseData.priority?.toLowerCase() || '';
        return `priority-${p}`;
    }

    get statusClass() {
        const s = this.caseData.status?.toLowerCase().replace(/\s+/g, '-') || '';
        return `status-${s}`;
    }

    get slaClass() {
        const sla = this.caseData.slaStatus?.toLowerCase().replace(/\s+/g, '-') || '';
        return `sla-${sla}`;
    }

    handleCardClick() {
        this[NavigationMixin.Navigate]({
            type: 'comm__namedPage',
            attributes: {
                name: 'Case_Detail__c'
            },
            state: {
                c__caseId: this.caseData.id
            }
        });
    }
}
