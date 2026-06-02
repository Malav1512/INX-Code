import { LightningElement, api } from 'lwc';

export default class KbUserManual extends LightningElement {
    @api categories = [];
    @api articles = [];

    // Find the main manual article
    get mainArticle() {
        const primary = this.articles.find(art => 
            art.Item_Type__c === 'USER_MANUAL' || 
            (art.Title__c && art.Title__c.toLowerCase().includes('user manual'))
        );
        
        if (primary) {
            return {
                id: primary.Id,
                title: primary.Title__c || 'IXM WEB User Manual',
                description: primary.Subtitle__c || '',
                content: primary.Content__c || '',
                ctaUrl: primary.External_Link__c || primary.File_URL__c || 'https://www.invixium.com',
                ctaLabel: primary.Download_Label__c || 'Access User Manual Online',
                version: primary.Version__c || '3.0',
                lastUpdated: primary.Release_Date__c || 'May 2026'
            };
        }

        // Fallback mockup structure if no record matches
        return {
            id: 'mock-manual',
            title: 'IXM WEB User Manual',
            description: 'The IXM WEB User Manual is a comprehensive help tool that is now available as part of IXM WEB 3.0 or via the Customer Portal. This manual provides detailed documentation, step-by-step guides, and troubleshooting information for all IXM WEB features and functionalities.',
            content: `
                <h3 class="manual-included-title">What's Included:</h3>
                <ul class="manual-included-list">
                    <li>Complete feature documentation for IXM WEB 3.0</li>
                    <li>Step-by-step configuration guides</li>
                    <li>User management and device setup tutorials</li>
                    <li>Integration instructions and API documentation</li>
                    <li>Troubleshooting guides and FAQs</li>
                    <li>Best practices and security guidelines</li>
                </ul>
            `,
            ctaUrl: 'https://www.invixium.com',
            ctaLabel: 'Access User Manual Online',
            version: '3.0',
            lastUpdated: 'May 2026'
        };
    }

    // Get all quick link articles
    get quickLinks() {
        const links = this.articles.filter(art => art.Is_Quick_Link__c === true);
        if (links.length > 0) {
            return links.map(art => ({
                id: art.Id,
                title: art.Title__c,
                url: art.External_Link__c || art.File_URL__c || '#'
            }));
        }

        // Fallback quicklinks
        return [
            { id: 'ql1', title: 'Getting Started with IXM WEB', url: '#' },
            { id: 'ql2', title: 'User Management', url: '#' },
            { id: 'ql3', title: 'Device Configuration', url: '#' },
            { id: 'ql4', title: 'Access Control Setup', url: '#' },
            { id: 'ql5', title: 'Reporting and Analytics', url: '#' },
            { id: 'ql6', title: 'Integration Guides', url: '#' },
            { id: 'ql7', title: 'System Administration', url: '#' },
            { id: 'ql8', title: 'Troubleshooting', url: '#' }
        ];
    }

    handleQuickLinkClick(event) {
        const url = event.currentTarget.dataset.url;
        if (url && url !== '#') {
            window.open(url, '_blank');
        }
    }

    handleAccessManual() {
        const url = this.mainArticle.ctaUrl;
        if (url) {
            window.open(url, '_blank');
        }
    }
}
