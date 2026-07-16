import { LightningElement, api } from 'lwc';

export default class KbUserManual extends LightningElement {
    @api categories = [];
    @api articles = [];

    // Find the main manual article
    get mainArticle() {
        const primary = this.articles.find(art => {
            const itemType = art.Item_Type__c ? art.Item_Type__c.toLowerCase().trim() : '';
            return itemType === 'user_manual' || itemType === 'user manual' ||
                (art.Title__c && art.Title__c.toLowerCase().includes('user manual'));
        });

        const manualArticle = primary || (this.articles.length ? this.articles[0] : null);
        if (manualArticle) {
            return {
                id: manualArticle.Id,
                title: manualArticle.Title__c || 'IXM WEB User Manual',
                description: manualArticle.Subtitle__c || '',
                content: manualArticle.Content__c || '',
                ctaUrl: manualArticle.External_Link__c || manualArticle.File_URL__c || 'https://www.invixium.com',
                ctaLabel: manualArticle.Download_Label__c || 'Access User Manual Online',
                version: manualArticle.Version__c || '3.0',
                lastUpdated: manualArticle.Release_Date__c || 'May 2026'
            };
        }
        return null;
    }

    get hasArticles() {
        return Array.isArray(this.articles) && this.articles.length > 0;
    }

    get hasQuickLinks() {
        return Array.isArray(this.quickLinks) && this.quickLinks.length > 0;
    }

    // Get all quick link articles
    get quickLinks() {
        const links = this.articles.filter(art => art.Is_Quick_Link__c === true || art.Is_Quick_Link__c === 'true');
        if (links.length > 0) {
            return links.map(art => ({
                id: art.Id,
                title: art.Title__c || 'Quick Link',
                url: art.External_Link__c || art.File_URL__c || '#'
            }));
        }

        const articleLinks = this.articles
            .slice(0, 8)
            .map(art => ({
                id: art.Id || `ql-${art.Title__c}`,
                title: art.Title__c || 'Knowledge Article',
                url: art.External_Link__c || art.File_URL__c || '#'
            }))
            .filter(link => link.title);

        if (articleLinks.length > 0) {
            return articleLinks;
        }

        return [];
    }

    handleQuickLinkClick(event) {
        const url = event.currentTarget.dataset.url;
        if (url && url !== '#') {
            window.open(url, '_blank');
        }
    }

    handleAccessManual() {
        const article = this.mainArticle;
        const url = article ? article.ctaUrl : null;
        if (url) {
            window.open(url, '_blank');
        }
    }
}