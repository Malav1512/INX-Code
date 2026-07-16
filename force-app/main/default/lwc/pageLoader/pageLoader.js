import { LightningElement, api } from 'lwc';

export default class PageLoader extends LightningElement {
    @api alternativeText = 'Loading...';
    @api size = 'large';
    @api variant = 'brand';
}